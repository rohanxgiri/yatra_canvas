"""Opt-in checks on a disposable localhost PostgreSQL cluster, never configured DBs."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path
from threading import Barrier
from uuid import uuid4

import psycopg
from psycopg import sql
import pytest
from sqlalchemy import event, text
from sqlmodel import SQLModel, Session, create_engine, select
from app.models import User, City, Trip
from app.models.account_library import AccountPreferences, AccountTripEntry
from app.routers.account_library import duplicate, DuplicateRequest


@pytest.fixture
def postgres(request):
    port = request.config.getoption('--library-postgres-port')
    if port is None:
        pytest.skip('Opt in with --library-postgres-port on a disposable local cluster.')
    name = 'library_test_' + uuid4().hex
    admin = psycopg.connect(host='127.0.0.1', port=port, user='postgres', dbname='postgres', autocommit=True)
    for role in ('anon', 'authenticated'):
        if not admin.execute('SELECT 1 FROM pg_roles WHERE rolname=%s', (role,)).fetchone():
            admin.execute(sql.SQL('CREATE ROLE {}').format(sql.Identifier(role)))
    admin.execute(sql.SQL('CREATE DATABASE {}').format(sql.Identifier(name)))
    engine = create_engine(f'postgresql+psycopg://postgres@127.0.0.1:{port}/{name}')
    # Simulate Supabase-style defaults, including an inherited PUBLIC grant.
    with engine.begin() as db:
        db.execute(text('ALTER DEFAULT PRIVILEGES GRANT ALL ON TABLES TO anon, authenticated, PUBLIC'))
    try:
        yield engine
    finally:
        engine.dispose()
        # This fixture owns the generated local database; it never targets a configured URL.
        admin.execute(sql.SQL('DROP DATABASE {} WITH (FORCE)').format(sql.Identifier(name)))
        admin.close()


def assert_private(engine, names):
    with engine.connect() as db:
        for name in names:
            assert db.execute(text('SELECT relrowsecurity FROM pg_class WHERE oid=to_regclass(:name)'), {'name': name}).scalar() is True
            for role in ('anon', 'authenticated'):
                for privilege in ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'):
                    assert db.execute(text('SELECT has_table_privilege(:role,:name,:privilege)'),
                                      {'role': role, 'name': name, 'privilege': privilege}).scalar() is False


def test_forward_migration_and_archive_recovery_on_postgres(postgres):
    root = Path(__file__).resolve().parents[1] / 'sql'
    with postgres.connect() as db:
        db.execute(text('CREATE TABLE users (id UUID PRIMARY KEY)'))
        db.commit()
    with closing(postgres.raw_connection()) as raw:
        raw.cursor().execute((root / 'add_account_library.sql').read_text())
    assert_private(postgres, ('account_preferences', 'account_trip_entries'))
    user = uuid4()
    with postgres.begin() as db:
        db.execute(text('INSERT INTO users VALUES (:id)'), {'id': user})
        db.execute(text('INSERT INTO account_preferences(user_id,favorites) VALUES (:id,\'["Jaipur"]\')'), {'id': user})
        db.execute(text("INSERT INTO account_trip_entries(user_id,trip_id) VALUES (:id,'offline_test')"), {'id': user})
    with closing(postgres.raw_connection()) as raw:
        raw.cursor().execute((root / 'rollback_account_library.sql').read_text())
    assert_private(postgres, ('account_preferences_archive', 'account_trip_entries_archive'))
    with postgres.begin() as db:
        assert db.execute(text('SELECT favorites FROM account_preferences_archive')).scalar() == ['Jaipur']
        assert db.execute(text('SELECT trip_id FROM account_trip_entries_archive')).scalar() == 'offline_test'
        db.execute(text('ALTER TABLE account_preferences_archive RENAME TO account_preferences'))
        db.execute(text('ALTER TABLE account_trip_entries_archive RENAME TO account_trip_entries'))


def test_metadata_creation_keeps_private_tables_protected(postgres):
    SQLModel.metadata.create_all(postgres)
    assert_private(postgres, ('account_preferences', 'account_trip_entries'))


def test_concurrent_same_key_copy_returns_one_original_copy(postgres):
    SQLModel.metadata.create_all(postgres)
    with Session(postgres) as db:
        user = User(name='Test', email='test@example.invalid', password_hash='unused')
        city = City(name='Test city', country='India', latitude=26.9, longitude=75.8)
        db.add_all([user, city]); db.commit(); db.refresh(user); db.refresh(city)
        trip = Trip(user_id=user.id, city_id=city.id, trip_name='Original', days=1)
        db.add(trip); db.commit(); db.refresh(trip)
        source, user_id = str(trip.id), user.id
    request_id = uuid4()
    barrier = Barrier(2)
    def run_copy():
        with Session(postgres) as db:
            owner = db.get(User, user_id)
            arrived = False
            # Force both initial provenance checks to observe an absent destination.
            def after_execute(conn, cursor, statement, parameters, context, many):
                nonlocal arrived
                if not arrived and 'account_trip_entries' in statement and str(request_id) in str(parameters):
                    arrived = True
                    barrier.wait(timeout=10)
            conn = db.connection()
            event.listen(conn, 'after_cursor_execute', after_execute)
            try:
                return duplicate(source, DuplicateRequest(request_id=request_id), owner, db)
            finally:
                event.remove(conn, 'after_cursor_execute', after_execute)
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda _: run_copy(), range(2)))
    assert results == [{'trip_id': str(request_id)}] * 2
    with Session(postgres) as db:
        copies = db.exec(select(Trip).where(Trip.id == request_id)).all()
        assert len(copies) == 1
        assert db.get(AccountTripEntry, (user_id, str(request_id))).copied_from == source
