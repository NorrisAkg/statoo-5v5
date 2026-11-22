import pytest
from app import security


@pytest.fixture(autouse=True, scope="session")
def _fast_pbkdf2_in_tests():
    """Réduit le nombre d'itérations PBKDF2 pendant les tests pour garder la suite rapide."""
    if not hasattr(security, "PBKDF2_ITERATIONS"):
        yield
        return
    original = security.PBKDF2_ITERATIONS
    security.PBKDF2_ITERATIONS = 1_000
    try:
        yield
    finally:
        security.PBKDF2_ITERATIONS = original
