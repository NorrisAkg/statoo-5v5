"""Tests TDD pour les correctifs performance/sécurité issus de l'audit."""
import copy
from urllib.parse import quote
from unittest.mock import patch

import pytest
from fastapi.testclient import TestClient
from sqlalchemy.sql.selectable import Select

from app import security
from app.main import create_app
from app.models import database

PASSWORD = 'Admin-Password-2026'


@pytest.fixture
def api():
    engine = database('sqlite:///:memory:')
    with patch('app.main.database', return_value=engine), patch('app.main.REGISTRATIONS_PER_HOUR', 10_000):
        app = create_app('sqlite:///:memory:')
        with TestClient(app) as client:
            yield client


def test_default_pbkdf2_iterations_is_at_least_600k():
    assert hasattr(security, 'DEFAULT_PBKDF2_ITERATIONS')
    assert security.DEFAULT_PBKDF2_ITERATIONS >= 600_000


def test_get_group_snapshot_does_not_lock_for_update_or_deepcopy_state(api):
    reg = api.post('/groups', json={
        'group_id': '#00000042',
        'name': 'Perf Test',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    })
    assert reg.status_code == 201, reg.text
    group_id = reg.json()['group_id']
    token = reg.json()['token']
    headers = {'Authorization': f'Bearer {token}'}

    for_update_called = False
    original_for_update = Select.with_for_update

    def spy_for_update(self, *args, **kwargs):
        nonlocal for_update_called
        for_update_called = True
        return original_for_update(self, *args, **kwargs)

    deepcopy_called = False
    original_deepcopy = copy.deepcopy

    def spy_deepcopy(obj, *args, **kwargs):
        nonlocal deepcopy_called
        deepcopy_called = True
        return original_deepcopy(obj, *args, **kwargs)

    with patch.object(Select, 'with_for_update', spy_for_update), patch('app.main.copy.deepcopy', spy_deepcopy):
        res = api.get(f"/groups/{quote(group_id)}", headers=headers)

    assert res.status_code == 200, res.text
    assert for_update_called is False, "GET /groups/{id} ne doit pas poser SELECT ... FOR UPDATE"
    assert deepcopy_called is False, "GET /groups/{id} ne doit pas appeler copy.deepcopy(group.state)"


def test_security_headers_and_no_store_on_private_routes(api):
    health = api.get('/health')
    assert health.status_code == 200
    assert health.headers.get('x-content-type-options') == 'nosniff'
    assert health.headers.get('x-frame-options') == 'DENY'
    assert health.headers.get('referrer-policy') == 'strict-origin-when-cross-origin'

    reg = api.post('/groups', json={
        'group_id': '#00000043',
        'name': 'Headers Test',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']
    token = reg.json()['token']
    snap = api.get(f'/groups/{quote(gid)}', headers={'Authorization': f'Bearer {token}'})
    assert snap.status_code == 200
    assert snap.headers.get('cache-control') == 'no-store'
    assert snap.headers.get('x-content-type-options') == 'nosniff'
    assert snap.headers.get('x-frame-options') == 'DENY'


def test_login_success_does_not_reset_global_ip_rate_limit(api):
    reg = api.post('/groups', json={
        'group_id': '#00000044',
        'name': 'RateLimit Test',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']

    # 18 échecs sur des identifiants distincts (quota IP = 20/min)
    for i in range(18):
        r = api.post('/auth/login', json={'group_id': gid, 'username': f'wrong{i}', 'password': 'Wrong-Password-123'})
        assert r.status_code == 401

    # 1 connexion réussie ne doit PAS remettre à zéro le compteur IP global
    ok = api.post('/auth/login', json={'group_id': gid, 'username': 'admin', 'password': PASSWORD})
    assert ok.status_code == 200

    # 3 nouveaux échecs doivent déclencher 429
    statuses = [
        api.post('/auth/login', json={'group_id': gid, 'username': f'spray{i}', 'password': 'Wrong-Password-123'}).status_code
        for i in range(3)
    ]
    assert 429 in statuses


def test_resolve_sport_conflict_updates_obligations_cancelled_flag(api):
    members = [{'id': f'm{i}', 'name': f'Joueur {i}'} for i in range(6)]
    reg = api.post('/groups', json={
        'group_id': '#00000045',
        'name': 'Resolve Obligations',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': members,
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']
    admin_h = {'Authorization': f"Bearer {reg.json()['token']}"}

    # Créer PDT + TR (ready() requis pour sync) et SG (2e auteur sport pour créer un conflit)
    for username, member_id, roles in [
        ('pdt', 'm0', ['PDT', 'TR']),
        ('sg', 'm1', ['SG']),
    ]:
        r = api.post(f'/groups/{quote(gid)}/accounts', headers=admin_h, json={
            'username': username, 'password': PASSWORD, 'member_id': member_id, 'roles': roles,
        })
        assert r.status_code == 201, r.text

    pdt_tok = api.post('/auth/login', json={'group_id': gid, 'username': 'pdt', 'password': PASSWORD}).json()['token']
    sg_tok = api.post('/auth/login', json={'group_id': gid, 'username': 'sg', 'password': PASSWORD}).json()['token']
    pdt_h = {'Authorization': f'Bearer {pdt_tok}'}
    sg_h = {'Authorization': f'Bearer {sg_tok}'}

    def sport_payload(status):
        return {
            'session': {
                'id': 's1', 'team_id': gid, 'played_at': '2026-11-22T18:00:00Z',
                'status': status, 'session_type': 'CLASSIC_2', 'is_ranked': 1,
                'allow_uneven_teams': 0, 'score_a': 2, 'score_b': 1, 'result': 'A',
                'unassigned_goals_a': 0, 'unassigned_goals_b': 0, 'unassigned_goals_c': 0,
            },
            'participations': [
                {'id': f'p{i}', 'session_id': 's1', 'player_id': f'm{i}', 'team': 'A' if i < 3 else 'B',
                 'goals': 2 if i == 0 else (1 if i == 3 else 0), 'assists': 0, 'yellow_cards': 0, 'red_cards': 0}
                for i in range(6)
            ],
            'is_active': False,
        }

    # 1. PDT publie la séance CLOSED -> obligation créée avec cancelled=False
    r1 = api.post(f'/groups/{quote(gid)}/sync', headers=pdt_h, json={
        'operation_id': 'op-1', 'domain': 'sport', 'occurrence_id': 'occ-1',
        'base_revision': 0, 'generation': 0, 'reason': '', 'payload': sport_payload('CLOSED'),
    })
    assert r1.status_code == 200 and r1.json()['status'] == 'accepted', r1.text

    # 2. SG envoie une version CANCELLED concurrente -> conflit
    r2 = api.post(f'/groups/{quote(gid)}/sync', headers=sg_h, json={
        'operation_id': 'op-2', 'domain': 'sport', 'occurrence_id': 'occ-1',
        'base_revision': 1, 'generation': 0, 'reason': 'Séance annulée', 'payload': sport_payload('CANCELLED'),
    })
    assert r2.status_code == 200 and r2.json()['status'] == 'conflict', r2.text

    # 3. PDT arbitre en faveur de op-2 (CANCELLED)
    res = api.post(f'/groups/{quote(gid)}/documents/sport/occ-1/resolve', headers=pdt_h, json={
        'revision': 1, 'candidate_id': 'op-2', 'reason': 'Confirmation annulation',
    })
    assert res.status_code == 200, res.text

    snap = api.get(f'/groups/{quote(gid)}', headers=pdt_h).json()
    assert snap['obligations']['occ-1']['cancelled'] is True


def test_get_group_snapshot_supports_etag_and_304_not_modified(api):
    reg = api.post('/groups', json={
        'group_id': '#00000046',
        'name': 'ETag Test',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']
    headers = {'Authorization': f"Bearer {reg.json()['token']}"}

    r1 = api.get(f'/groups/{quote(gid)}', headers=headers)
    assert r1.status_code == 200
    etag1 = r1.headers.get('etag')
    assert etag1 and etag1.startswith('"')

    r2 = api.get(f'/groups/{quote(gid)}', headers={**headers, 'If-None-Match': etag1})
    assert r2.status_code == 304
    assert r2.content == b''
    assert r2.headers.get('etag') == etag1

    # Mutation -> nouvel ETag, 200 OK
    m = api.put(f'/groups/{quote(gid)}/members', headers=headers, json=[
        {'id': 'a', 'name': 'Alice'},
        {'id': 'b', 'name': 'Bob'},
    ])
    assert m.status_code == 200, m.text

    r3 = api.get(f'/groups/{quote(gid)}', headers={**headers, 'If-None-Match': etag1})
    assert r3.status_code == 200
    assert r3.headers.get('etag') != etag1


def test_put_members_validates_schema_and_rejects_oversized_fields(api):
    reg = api.post('/groups', json={
        'group_id': '#00000047',
        'name': 'Members Schema',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']
    headers = {'Authorization': f"Bearer {reg.json()['token']}"}

    # Nom trop long -> 422
    r_long = api.put(f'/groups/{quote(gid)}/members', headers=headers, json=[
        {'id': 'a', 'name': 'A' * 200},
    ])
    assert r_long.status_code == 422

    # Champ arbitraire non autorisé -> 422
    r_extra = api.put(f'/groups/{quote(gid)}/members', headers=headers, json=[
        {'id': 'a', 'name': 'Alice', 'evil_blob': 'X' * 5000},
    ])
    assert r_extra.status_code == 422

    # Champs légitimes acceptés (incluant avatar_url null et data URI base64) -> 200
    r_ok = api.put(f'/groups/{quote(gid)}/members', headers=headers, json=[
        {
            'id': 'a',
            'name': 'Alice',
            'nickname': 'Ali',
            'avatar_url': 'data:image/jpeg;base64,' + 'A' * 1024,
            'is_active': 1,
            'created_at': '2026-11-22T18:00:00Z',
            'updated_at': '2026-11-22T18:00:00Z',
        },
        {'id': 'b', 'name': 'Bob', 'avatar_url': None, 'is_active': 1},
    ])
    assert r_ok.status_code == 200, r_ok.text


def test_token_table_has_indexes_and_purges_expired_tokens():
    from datetime import datetime, timedelta, timezone
    from sqlalchemy.orm import Session
    from app.models import Token

    index_cols = {
        tuple(col.name for col in idx.columns)
        for idx in Token.__table__.indexes
    }
    assert ('group_id', 'account_id') in index_cols
    assert ('expires_at',) in index_cols

    engine = database('sqlite:///:memory:')
    with patch('app.main.database', return_value=engine), patch('app.main.REGISTRATIONS_PER_HOUR', 10_000):
        app = create_app('sqlite:///:memory:')
        with TestClient(app) as client:
            reg = client.post('/groups', json={
                'group_id': '#00000048',
                'name': 'Purge Test',
                'username': 'admin',
                'password': PASSWORD,
                'shared_username': 'membres',
                'shared_password': PASSWORD,
                'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
                'members': [{'id': 'a', 'name': 'Alice'}],
            })
            assert reg.status_code == 201
            gid = reg.json()['group_id']

            with Session(engine) as s, s.begin():
                s.add(Token(
                    digest='0' * 64,
                    group_id=gid,
                    account_id='expired-acc',
                    expires_at=datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(days=1),
                ))

            # Un nouveau login doit purger le token expiré
            login = client.post('/auth/login', json={'group_id': gid, 'username': 'admin', 'password': PASSWORD})
            assert login.status_code == 200

            with Session(engine) as s:
                assert s.get(Token, '0' * 64) is None


def test_validate_sport_accepts_datetime_local_without_seconds_and_rejects_invalid(api):
    reg = api.post('/groups', json={
        'group_id': '#00000049',
        'name': 'Date Format Test',
        'username': 'admin',
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}, {'id': 'b', 'name': 'Bob'}],
    })
    assert reg.status_code == 201
    gid = reg.json()['group_id']
    headers = {'Authorization': f"Bearer {reg.json()['token']}"}
    assert api.post(f'/groups/{quote(gid)}/accounts', headers=headers, json={
        'username': 'pdt', 'password': PASSWORD, 'member_id': 'a', 'roles': ['PDT'],
    }).status_code == 201
    assert api.post(f'/groups/{quote(gid)}/accounts', headers=headers, json={
        'username': 'tr', 'password': PASSWORD, 'member_id': 'b', 'roles': ['TR'],
    }).status_code == 201

    def sync_session(op_id: str, occ_id: str, played_at: str):
        return api.post(f'/groups/{quote(gid)}/sync', headers=headers, json={
            'operation_id': op_id,
            'occurrence_id': occ_id,
            'domain': 'sport',
            'base_revision': 0,
            'generation': 0,
            'payload': {
                'session': {
                    'id': occ_id,
                    'team_id': gid,
                    'played_at': played_at,
                    'status': 'DRAFT',
                    'session_type': 'CLASSIC_2',
                },
                'participations': [
                    {'id': f'{occ_id}-p1', 'session_id': occ_id, 'player_id': 'a', 'team': 'A'},
                    {'id': f'{occ_id}-p2', 'session_id': occ_id, 'player_id': 'b', 'team': 'B'},
                ],
            },
        })

    # Formats ISO 8601 valides (incluant datetime-local HTML sans secondes)
    for idx, valid_dt in enumerate([
        '2026-11-27T21:41',
        '2026-11-27 21:41',
        '2026-11-27T21:41Z',
        '2026-11-27T21:41+01:00',
        '2026-11-27T21:41:05',
        '2026-11-27',
    ]):
        res = sync_session(f'op-valid-{idx}', f's-valid-{idx}', valid_dt)
        assert res.status_code == 200, f'Expected 200 for {valid_dt!r}, got {res.status_code}: {res.text}'

    # Formats invalides toujours rejetés en 422
    for idx, invalid_dt in enumerate([
        '2026-02-30T10:00',
        '2026-11-27T25:99',
        '2026-11-27T21',
        'not-a-date',
        '',
    ]):
        res = sync_session(f'op-invalid-{idx}', f's-invalid-{idx}', invalid_dt)
        assert res.status_code == 422, f'Expected 422 for {invalid_dt!r}, got {res.status_code}: {res.text}'
        assert res.json()['detail'] == 'Date de séance invalide'

