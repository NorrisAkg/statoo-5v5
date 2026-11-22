"""Accès membre en lecture seule par code d'invitation révocable (opt-in Admin)."""
from urllib.parse import quote
from unittest.mock import patch

import pytest
from fastapi.testclient import TestClient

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


def register(client, group_id='#00000001', username='admin'):
    body = {
        'group_id': group_id,
        'name': f'Groupe {group_id}',
        'username': username,
        'password': PASSWORD,
        'shared_username': 'membres',
        'shared_password': PASSWORD,
        'recovery_code': 'ABCD-EFGH-JKLM-NPQR',
        'members': [{'id': 'a', 'name': 'Alice'}],
    }
    response = client.post('/groups', json=body)
    assert response.status_code == 201, response.text
    data = response.json()
    return data['group_id'], {'Authorization': f"Bearer {data['token']}"}


def enable_invite(client, group_id, admin_headers):
    res = client.post(f'/groups/{quote(group_id)}/readonly-invite', headers=admin_headers)
    assert res.status_code == 200, res.text
    payload = res.json()
    assert payload['enabled'] is True
    assert isinstance(payload['invite_code'], str) and len(payload['invite_code']) >= 8
    return payload['invite_code']


def test_join_readonly_disabled_by_default_without_invite(api):
    group_id, _ = register(api)
    # Sans code d'invitation -> 422 (champ requis)
    res_missing = api.post('/groups/join-readonly', json={'group_id': group_id})
    assert res_missing.status_code == 422

    # Avec un code alors que l'opt-in n'est pas activé -> 401
    res_disabled = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': 'AAAA-BBBB'})
    assert res_disabled.status_code == 401


@pytest.mark.parametrize('format_fn', [lambda gid: gid, lambda gid: gid.lstrip('#'), lambda gid: f'  {gid}  '])
def test_join_readonly_nominal_with_valid_invite_code(api, format_fn):
    group_id, admin_headers = register(api)
    invite_code = enable_invite(api, group_id, admin_headers)

    res = api.post('/groups/join-readonly', json={'group_id': format_fn(group_id), 'invite_code': f'  {invite_code}  '})
    assert res.status_code == 200, res.text
    data = res.json()
    assert data['group_id'] == group_id
    assert data['token']
    assert data['expires_at']
    assert data['account']['shared'] is True
    assert data['account']['roles'] == ['MEMBER']


def test_join_readonly_filters_sensitive_fields_and_forbids_mutations(api):
    group_id, admin_headers = register(api)
    invite_code = enable_invite(api, group_id, admin_headers)

    res = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': invite_code})
    assert res.status_code == 200, res.text
    token = res.json()['token']
    headers = {'Authorization': f'Bearer {token}'}

    gid = quote(group_id)
    get_res = api.get(f'/groups/{gid}', headers=headers)
    assert get_res.status_code == 200, get_res.text
    snap = get_res.json()
    # Données sensibles masquées pour le compte collectif / lecture seule
    assert snap['audit'] == []
    assert snap['leaders'] == []
    assert 'accounts' not in snap
    assert 'recovery' not in snap

    # L'admin voit toujours les dirigeants, l'audit et l'état de l'invitation (sans le code en clair)
    admin_snap = api.get(f'/groups/{gid}', headers=admin_headers).json()
    assert len(admin_snap['leaders']) >= 1
    assert len(admin_snap['audit']) >= 1
    assert admin_snap['readonly_invite']['enabled'] is True
    assert 'invite_code' not in admin_snap['readonly_invite']
    assert 'hash' not in admin_snap['readonly_invite']

    # Mutation refusée (403)
    mut_res = api.put(
        f'/groups/{gid}/shared-access',
        headers=headers,
        json={'group_id': group_id, 'username': 'membres', 'password': PASSWORD},
    )
    assert mut_res.status_code == 403


def test_readonly_invite_rotation_and_revocation_invalidate_tokens(api):
    group_id, admin_headers = register(api)
    code_v1 = enable_invite(api, group_id, admin_headers)

    # Connexion avec le code v1
    res_v1 = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': code_v1})
    assert res_v1.status_code == 200
    token_v1 = res_v1.json()['token']
    gid = quote(group_id)
    assert api.get(f'/groups/{gid}', headers={'Authorization': f'Bearer {token_v1}'}).status_code == 200

    # Rotation -> ancien code et ancien token révoqués
    code_v2 = enable_invite(api, group_id, admin_headers)
    assert code_v2 != code_v1
    assert api.get(f'/groups/{gid}', headers={'Authorization': f'Bearer {token_v1}'}).status_code == 401
    assert api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': code_v1}).status_code == 401

    # Connexion avec le nouveau code v2
    res_v2 = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': code_v2})
    assert res_v2.status_code == 200
    token_v2 = res_v2.json()['token']
    assert api.get(f'/groups/{gid}', headers={'Authorization': f'Bearer {token_v2}'}).status_code == 200

    # Révocation complète (DELETE) -> code v2 et token v2 révoqués
    del_res = api.delete(f'/groups/{gid}/readonly-invite', headers=admin_headers)
    assert del_res.status_code == 200
    assert del_res.json()['enabled'] is False
    assert api.get(f'/groups/{gid}', headers={'Authorization': f'Bearer {token_v2}'}).status_code == 401
    assert api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': code_v2}).status_code == 401


def test_readonly_invite_multi_tenant_isolation_and_rbac(api):
    gid_a, admin_a = register(api, group_id='#00000001')
    gid_b, admin_b = register(api, group_id='#00000002')
    code_a = enable_invite(api, gid_a, admin_a)
    enable_invite(api, gid_b, admin_b)

    # Le code du groupe A ne fonctionne pas sur le groupe B
    res_cross = api.post('/groups/join-readonly', json={'group_id': gid_b, 'invite_code': code_a})
    assert res_cross.status_code == 401

    # L'admin du groupe A ne peut pas révoquer/régénérer le code du groupe B
    assert api.post(f'/groups/{quote(gid_b)}/readonly-invite', headers=admin_a).status_code == 403
    assert api.delete(f'/groups/{quote(gid_b)}/readonly-invite', headers=admin_a).status_code == 403

    # Un compte membre ne peut pas générer ni révoquer de code
    member_token = api.post('/groups/join-readonly', json={'group_id': gid_a, 'invite_code': code_a}).json()['token']
    member_headers = {'Authorization': f'Bearer {member_token}'}
    assert api.post(f'/groups/{quote(gid_a)}/readonly-invite', headers=member_headers).status_code == 403
    assert api.delete(f'/groups/{quote(gid_a)}/readonly-invite', headers=member_headers).status_code == 403


def test_join_readonly_unknown_group_and_wrong_code_return_same_401(api):
    group_id, admin_headers = register(api)
    enable_invite(api, group_id, admin_headers)

    res_unknown = api.post('/groups/join-readonly', json={'group_id': '#99999999', 'invite_code': 'AAAA-BBBB'})
    res_wrong = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': 'WRONG-CODE'})
    assert res_unknown.status_code == 401
    assert res_wrong.status_code == 401
    assert res_unknown.json()['detail'] == res_wrong.json()['detail']


@pytest.mark.parametrize('bad_id', ['', '   ', '#', '#   '])
def test_join_readonly_invalid_format_returns_422(api, bad_id):
    res = api.post('/groups/join-readonly', json={'group_id': bad_id, 'invite_code': 'AAAA-BBBB'})
    assert res.status_code == 422


@pytest.mark.parametrize('bad_code', ['', '   '])
def test_join_readonly_empty_invite_code_returns_422(api, bad_code):
    res = api.post('/groups/join-readonly', json={'group_id': '#00000001', 'invite_code': bad_code})
    assert res.status_code == 422


def test_join_readonly_rate_limited_per_ip(api):
    group_id, admin_headers = register(api)
    code = enable_invite(api, group_id, admin_headers)
    statuses = [
        api.post('/groups/join-readonly', json={'group_id': '#99999999', 'invite_code': 'AAAA-BBBB'}).status_code
        for _ in range(15)
    ]
    assert 429 in statuses
    # Même un groupe et code valides sont bloqués une fois le quota IP dépassé
    res = api.post('/groups/join-readonly', json={'group_id': group_id, 'invite_code': code})
    assert res.status_code == 429


def test_cors_allows_delete_for_readonly_invite_revocation(monkeypatch):
    monkeypatch.setenv('CORS_ORIGINS', 'https://statoo.vercel.app')
    engine = database('sqlite:///:memory:')
    with patch('app.main.database', return_value=engine):
        app = create_app('sqlite:///:memory:')
        with TestClient(app) as client:
            res = client.options(
                '/groups/%2300000001/readonly-invite',
                headers={
                    'Origin': 'https://statoo.vercel.app',
                    'Access-Control-Request-Method': 'DELETE',
                    'Access-Control-Request-Headers': 'Authorization',
                },
            )
            assert res.status_code == 200, res.text
            assert 'DELETE' in res.headers.get('access-control-allow-methods', '')
