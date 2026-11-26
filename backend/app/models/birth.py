from datetime import date, datetime

from sqlalchemy import (
    Date,
    DateTime,
    Enum,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    Integer,
    String,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.core.species import Species


class BirthEvent(Base):
    __tablename__ = "birth_events"
    __table_args__ = (
        ForeignKeyConstraint(["species", "animal_id"], ["animals.species", "animals.animal_id"]),
        ForeignKeyConstraint(["species", "mother_id"], ["animals.species", "animals.animal_id"]),
        UniqueConstraint("species", "animal_id", "revision", name="birth_animal_revision"),
        UniqueConstraint("actor_id", "local_event_key", name="birth_source_event"),
        Index("birth_mother", "species", "mother_id"),
    )
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    species: Mapped[Species] = mapped_column(Enum(Species, native_enum=False))
    animal_id: Mapped[str] = mapped_column(String(64))
    mother_id: Mapped[str | None] = mapped_column(String(64))
    revision: Mapped[int] = mapped_column(Integer)
    local_event_key: Mapped[str] = mapped_column(String(32))
    birth_date: Mapped[date] = mapped_column(Date)
    precision: Mapped[str] = mapped_column(String(16))
    sex: Mapped[str] = mapped_column(String(16))
    breed: Mapped[str] = mapped_column(String(120))
    notes: Mapped[str] = mapped_column(String(1000))
    correction_of: Mapped[str | None] = mapped_column(ForeignKey("birth_events.id"), unique=True)
    actor_id: Mapped[str] = mapped_column(String(100))
    received_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
