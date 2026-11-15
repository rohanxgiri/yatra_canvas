import copy
import sqlite3
from datetime import date, time
from pathlib import Path
from uuid import UUID, uuid4
import pytest
from sqlmodel import select
from test_integrated_auth_admin import setup, headers
from app.models import Trip, TripDay, TripPreference, User, UserSavedPlace, Place, TripItinerary
from app.models.account_library import AccountTripEntry


def snapshot():
    request = str(uuid4())
    trip = f"offline_{request}"
    return {"request": {"request_id": request}, "pack_version": "test-v1", "stale": False,
        "trip": {"trip_id": trip, "city_id": "jaipur", "city": {"id": "jaipur", "name": "Jaipur", "country": "India", "latitude": 26.9, "longitude": 75.8},
                 "trip_name": "My Jaipur plan", "start_date": "2026-12-01", "days": 1, "preferences": ["Nature", "Balanced"]},
        "days": [{"id": f"{trip}:day:1", "trip_id": trip, "day_number": 1, "date": "2026-12-01", "day_type": "FULL_DAY", "start_time": "09:00", "end_time": "19:00"}],
        "saved": [{"id": f"{trip}:saved:fort", "trip_id": trip, "place_id": "fort", "assignment_mode": "LOCKED", "assigned_day_id": f"{trip}:day:1", "place": {"name": "Fort"}}],
        "route": {"optimized_places": [{"name": "Fort", "day_number": 1}]}}


def test_preferences_identity_validation_and_revision(setup):
    client, session, admin, user, city = setup
    path = "/api/account/preferences"
    assert client.get(path).status_code == 401
    assert client.get(path, headers=headers(admin)).status_code == 403
    assert client.get(path, headers=headers(user)).json()["revision"] == 0
    saved = client.patch(path, headers=headers(user), json={"expected_revision": 0, "favorites": ["Jaipur", "Jaipur"], "pace": "Relaxed", "interests": ["Nature"]})
    assert saved.status_code == 200, saved.text
    assert saved.json() == {"favorites": ["Jaipur"], "pace": "Relaxed", "interests": ["Nature"], "revision": 1}
    assert client.get(path, headers=headers(user)).json() == saved.json()
    assert client.patch(path, headers=headers(user), json={"expected_revision": 0, "pace": "Packed"}).status_code == 409
    for extra in ({"user_id": str(admin.id)}, {"pace": "Anything"}, {"favorites": [" "]}, {"favorites": ["x" * 121]}):
        assert client.patch(path, headers=headers(user), json={"expected_revision": 1, **extra}).status_code == 422
    other = User(name="Other", email="other-library@example.org", password_hash="unused")
    session.add(other)
    session.commit()
    assert client.get(path, headers=headers(other)).json()["favorites"] == []
    user.is_active = False
    session.add(user)
    session.commit()
    assert client.get(path, headers=headers(user)).status_code == 403


def make_online(session, user, city):
    trip = Trip(user_id=user.id, city_id=city.id, trip_name="Jaipur weekend", days=2, start_date=date(2026, 12, 1), arrival_place="Hotel")
    session.add(trip)
    session.commit()
    day = TripDay(trip_id=trip.id, day_number=1, date=date(2026, 12, 1), day_type="FULL_DAY", start_time=time(9), end_time=time(19))
    session.add(day)
    place = Place(city_id=city.id, name="Fort", category="heritage", latitude=26.9, longitude=75.8)
    session.add(place)
    session.commit()
    session.add(TripPreference(trip_id=trip.id, preference="Nature", weight=2))
    session.add(UserSavedPlace(trip_id=trip.id, place_id=place.id, assignment_mode="LOCKED", assigned_day_id=day.id, notes="Keep this stop"))
    session.add(TripItinerary(trip_id=trip.id, place_id=place.id, day_number=1, visit_order=1, status="COMPLETED"))
    session.commit()
    return trip, day


def test_online_list_rename_archive_trash_restore_and_ownership(setup):
    client, session, admin, user, city = setup
    trip, day = make_online(session, user, city)
    base = "/api/account/trips"
    rows = client.get(base, headers=headers(user)).json()
    assert rows["items"][0]["id"] == str(trip.id)
    assert rows["items"][0]["trip"]["city"]["name"] == "Jaipur"
    path = base + "/" + str(trip.id)
    renamed = client.patch(path, headers=headers(user), json={"expected_revision": 0, "title": "  Family holiday  "})
    assert renamed.status_code == 200, renamed.text
    assert session.get(Trip, trip.id).trip_name == "Family holiday"
    assert client.patch(path, headers=headers(user), json={"expected_revision": 0, "title": "Stale"}).status_code == 409
    assert client.patch(path, headers=headers(user), json={"expected_revision": 1, "state": "archived"}).status_code == 200
    assert client.get(base, headers=headers(user)).json()["items"][0]["state"] == "archived"
    assert client.patch(path, headers=headers(user), json={"expected_revision": 2, "state": "deleted"}).status_code == 200
    for suffix in ("", "/days", "/saved-places", "/itinerary"):
        assert client.get(f"/trips/{trip.id}" + suffix, headers=headers(user)).status_code == 404
    assert session.get(Trip, trip.id) is not None
    assert client.get(f"/api/admin/trips/{trip.id}", headers=headers(admin)).status_code == 200
    assert client.patch(path, headers=headers(user), json={"expected_revision": 3, "state": "active"}).status_code == 200
    assert client.get(f"/trips/{trip.id}", headers=headers(user)).status_code == 200
    other = User(name="Other", email="second-library@example.org", password_hash="unused")
    session.add(other)
    session.commit()
    assert client.get(base, headers=headers(other)).json()["items"] == []
    assert client.patch(path, headers=headers(other), json={"expected_revision": 0, "state": "deleted"}).status_code == 404
    assert client.get(base).status_code == 401


def test_duplicate_preserves_day_locks_and_selections_without_execution_history(setup):
    client, session, admin, user, city = setup
    trip, day = make_online(session, user, city)
    key = str(uuid4())
    path = f"/api/account/trips/{trip.id}/duplicate"
    response = client.post(path, headers=headers(user), json={"request_id": key})
    assert response.status_code == 201, response.text
    assert response.json()["trip_id"] == key
    assert client.post(path, headers=headers(user), json={"request_id": key}).json() == response.json()
    new_days = session.exec(select(TripDay).where(TripDay.trip_id == UUID(key))).all()
    new_saved = session.exec(select(UserSavedPlace).where(UserSavedPlace.trip_id == UUID(key))).one()
    assert new_days[0].id != day.id and new_saved.assigned_day_id == new_days[0].id
    assert new_saved.notes == "Keep this stop"
    assert session.exec(select(TripItinerary).where(TripItinerary.trip_id == UUID(key))).all() == []
    assert session.exec(select(TripItinerary).where(TripItinerary.trip_id == trip.id)).one().status == "COMPLETED"


def test_offline_backup_cross_client_roundtrip_revision_and_copy(setup):
    client, session, admin, user, city = setup
    value = snapshot()
    id = value["trip"]["trip_id"]
    path = f"/api/account/trips/{id}/backup"
    result = client.put(path, headers=headers(user), json={"expected_revision": 0, "payload": value})
    assert result.status_code == 200, result.text
    restored = client.get(path, headers=headers(user)).json()
    assert restored["payload"] == value and restored["revision"] == 1
    assert client.put(path, headers=headers(user), json={"expected_revision": 0, "payload": value}).status_code == 409
    rows = client.get("/api/account/trips", headers=headers(user)).json()["items"]
    assert rows[0]["kind"] == "offline" and rows[0]["trip"] == value["trip"]
    key = str(uuid4())
    copied = client.post(f"/api/account/trips/{id}/duplicate", headers=headers(user), json={"request_id": key})
    assert copied.status_code == 201, copied.text
    new = client.get(f"/api/account/trips/offline_{key}/backup", headers=headers(user)).json()["payload"]
    assert new["days"][0]["id"] == f"offline_{key}:day:1"
    assert new["saved"][0]["assigned_day_id"] == f"offline_{key}:day:1"
    assert new["route"] is None
    assert client.get(path, headers=headers(user)).json()["payload"]["route"] == value["route"]
    other = User(name="Other", email="backup-other@example.org", password_hash="unused")
    session.add(other)
    session.commit()
    assert client.get(path, headers=headers(other)).status_code == 404
    assert client.get(path, headers=headers(admin)).status_code == 403


@pytest.mark.parametrize("damage", ["trip", "day", "assignment", "oversize"])
def test_invalid_backup_cannot_import_foreign_identities(setup, damage):
    client, _, _, user, _ = setup
    value = snapshot()
    id = value["trip"]["trip_id"]
    if damage == "trip": value["trip"]["trip_id"] = "other"
    if damage == "day": value["days"][0]["trip_id"] = "other"
    if damage == "assignment": value["saved"][0]["assigned_day_id"] = "other:day:1"
    if damage == "oversize": value["padding"] = "x" * 2_000_001
    assert client.put(f"/api/account/trips/{id}/backup", headers=headers(user), json={"expected_revision": 0, "payload": value}).status_code == 422


def test_pagination_and_incomplete_legacy_records_are_preserved(setup):
    client, session, _, user, city = setup
    for i in range(3): session.add(Trip(user_id=user.id, city_id=city.id, trip_name=f"Legacy {i}", days=1))
    session.commit()
    first = client.get("/api/account/trips?limit=2", headers=headers(user)).json()
    assert first["has_more"] is True and first["next_offset"] == 2
    assert first["items"][0]["trip"]["incomplete"] is True
    second = client.get("/api/account/trips?limit=2&offset=2", headers=headers(user)).json()
    assert len(second["items"]) == 1 and second["has_more"] is False
    assert set(x['id'] for x in first['items']).isdisjoint(x['id'] for x in second['items'])


def test_sql_upgrade_and_archival_rollback_preserve_library_rows():
    root = Path(__file__).resolve().parents[1] / "sql"
    db = sqlite3.connect(":memory:")
    db.execute("CREATE TABLE users(id UUID PRIMARY KEY)")
    db.execute("INSERT INTO users VALUES ('test-user')")
    db.commit()
    # SQLite exercises additive schema and archival recovery. The PostgreSQL-only
    # grant/RLS section is exercised against an isolated PostgreSQL instance.
    schema = (root / "add_account_library.sql").read_text().split('-- PostgreSQL private API boundary.')[0]
    db.executescript(schema + 'COMMIT;')
    db.execute("INSERT INTO account_preferences(user_id,favorites) VALUES ('test-user','[\"Jaipur\"]')")
    db.execute("INSERT INTO account_trip_entries(user_id,trip_id) VALUES ('test-user','offline_test')")
    db.commit()
    db.executescript((root / "rollback_account_library.sql").read_text())
    assert db.execute("SELECT favorites FROM account_preferences_archive").fetchone()[0] == '["Jaipur"]'
    assert db.execute("SELECT trip_id FROM account_trip_entries_archive").fetchone()[0] == 'offline_test'
    db.execute("ALTER TABLE account_preferences_archive RENAME TO account_preferences")
    db.execute("ALTER TABLE account_trip_entries_archive RENAME TO account_trip_entries")
    assert db.execute("SELECT COUNT(*) FROM account_preferences").fetchone()[0] == 1
    db.close()
