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
