"""Private traveller library metadata, separate from canonical city data."""
from datetime import datetime, timezone
from uuid import UUID
from sqlalchemy import JSON, CheckConstraint, Column, DateTime, DDL, event
from sqlmodel import SQLModel, Field


class AccountPreferences(SQLModel, table=True):
    __tablename__ = "account_preferences"
    user_id: UUID = Field(primary_key=True, foreign_key="users.id")
    favorites: list = Field(default_factory=list, sa_column=Column(JSON, nullable=False))
    interests: list = Field(default_factory=list, sa_column=Column(JSON, nullable=False))
    pace: str = Field(default="Balanced", max_length=20)
    revision: int = Field(default=0)


class AccountTripEntry(SQLModel, table=True):
    __tablename__ = "account_trip_entries"
    __table_args__ = (CheckConstraint("state IN ('active','archived','deleted')", name="ck_account_trip_state"),)
    user_id: UUID = Field(primary_key=True, foreign_key="users.id")
    trip_id: str = Field(primary_key=True, max_length=100)
    state: str = Field(default="active", max_length=20)
    title: str | None = Field(default=None, max_length=160)
    payload: dict | None = Field(default=None, sa_column=Column(JSON(none_as_null=True)))
    revision: int = Field(default=0)
    copied_from: str | None = Field(default=None, max_length=100)
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), sa_column=Column(DateTime(timezone=True), nullable=False))


# Keep fresh PostgreSQL metadata-created tables as private as upgraded databases.
# SQLite has no roles/RLS and uses the existing FastAPI owner checks in local tests.
for _table in (AccountPreferences.__table__, AccountTripEntry.__table__):
    for _statement in (
        'ALTER TABLE %(fullname)s ENABLE ROW LEVEL SECURITY',
        'REVOKE ALL ON TABLE %(fullname)s FROM PUBLIC',
        """DO $private_library$
        BEGIN
          IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'anon') THEN
            REVOKE ALL ON TABLE %(fullname)s FROM anon;
          END IF;
          IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'authenticated') THEN
            REVOKE ALL ON TABLE %(fullname)s FROM authenticated;
          END IF;
        END $private_library$""",
    ):
        event.listen(_table, 'after_create', DDL(_statement).execute_if(dialect='postgresql'))
