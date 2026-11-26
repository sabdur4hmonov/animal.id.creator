from datetime import UTC, date, datetime
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, HTTPException, Request
from pydantic import Field, field_validator
from sqlalchemy import exists, select
from sqlalchemy.orm import aliased

from app.api.business import SessionDep, enabled
from app.api.registry import RequestKey
from app.core.auth import PrincipalDep
from app.core.roles import require_role
from app.core.species import Species
from app.models.birth import BirthEvent
from app.models.business import Animal
from app.schemas.common import StrictInput
from app.services.idempotency import lock_request
from app.services.registration import audit
from app.services.registry import require_record, run_operation, utc

router = APIRouter(prefix="/api/v1/registry/animals/{species}/{animal_id}/birth")


class BirthInput(StrictInput):
    local_event_key: str = Field(pattern=r"^[a-f0-9]{32}$")
    birth_date: date
    precision: Literal["exact", "estimated"]
    sex: Literal["female", "male", "unknown"]
    breed: str = Field(default="", max_length=120)
    notes: str = Field(default="", max_length=1000)
    mother_id: str | None = Field(default=None, min_length=1, max_length=64, pattern=r"^[A-Z0-9_-]+$")
    correction_of: UUID | None = None

    @field_validator("birth_date")
    @classmethod
    def chronology(cls, value):
        if value > datetime.now(UTC).date():
            raise ValueError("Future birth dates are not accepted")
        return value

    @field_validator("breed", "notes")
    @classmethod
    def clean(cls, value):
        if any(ord(c) < 32 and c not in "\n\t" for c in value):
            raise ValueError("Visible text is required")
        return value.strip()


def birth_view(row):
    return {
        column: getattr(row, column)
        for column in (
            "id",
            "animal_id",
            "mother_id",
            "revision",
            "local_event_key",
            "precision",
            "sex",
            "breed",
            "notes",
            "correction_of",
            "actor_id",
        )
    } | {
        "species": row.species.value,
        "birth_date": row.birth_date.isoformat(),
        "received_at": utc(row.received_at).isoformat(),
    }


def birth_history(session, species, animal_id):
    return session.scalars(
        select(BirthEvent)
        .where(
            BirthEvent.species == species,
            BirthEvent.animal_id == animal_id,
        )
        .order_by(BirthEvent.revision.desc())
    ).all()


def offspring(session, species, mother_id, principal):
    successor = aliased(BirthEvent)
    query = select(BirthEvent).where(
        BirthEvent.species == species,
        BirthEvent.mother_id == mother_id,
        ~exists(select(successor.id).where(successor.correction_of == BirthEvent.id)),
    )
    if principal.role == "operator":
        query = query.join(
            Animal, (Animal.species == BirthEvent.species) & (Animal.animal_id == BirthEvent.animal_id)
        )
        query = query.where(Animal.registered_by == principal.operator_id)
    return session.scalars(query.order_by(BirthEvent.birth_date.desc(), BirthEvent.animal_id)).all()


def check_access(session, species, animal_id, principal):
    animal = require_record(session, species, animal_id)
    if principal.role == "operator" and animal.registered_by != principal.operator_id:
        raise HTTPException(403, "Birth record requires access to this animal")


@router.get("")
def get_birth(
    species: Species, animal_id: str, request: Request, session: SessionDep, principal: PrincipalDep
):
    enabled(request, species)
    check_access(session, species, animal_id, principal)
    return {
        "history": [birth_view(row) for row in birth_history(session, species, animal_id)],
        "offspring": [birth_view(row) for row in offspring(session, species, animal_id, principal)],
    }


@router.post("", status_code=201)
def add_birth(
    species: Species,
    animal_id: str,
    body: BirthInput,
    request: Request,
    session: SessionDep,
    principal: PrincipalDep,
    key: RequestKey,
):
    enabled(request, species)
    require_role(principal, "admin", "operator")
    check_access(session, species, animal_id, principal)

    def create():
        # Serialize lineage edits so two simultaneous corrections cannot create a cycle.
        lock_request(session, "birth-lineage", species.value)
        previous = next(iter(birth_history(session, species, animal_id)), None)
        correction = str(body.correction_of) if body.correction_of else None
        if correction != (previous.id if previous else None):
            raise HTTPException(409, "Correct the latest birth revision")
        if session.scalar(
            select(BirthEvent.id).where(
                BirthEvent.actor_id == principal.operator_id,
                BirthEvent.local_event_key == body.local_event_key,
            )
        ):
            raise HTTPException(409, "Retry the original request key for this source")
        seen = {animal_id}
        mother = body.mother_id
        if mother:
            check_access(session, species, mother, principal)
        while mother:
            if mother in seen:
                raise HTTPException(422, "Mother links cannot form a cycle")
            seen.add(mother)
            ancestor = next(iter(birth_history(session, species, mother)), None)
            mother = ancestor.mother_id if ancestor else None
        row = BirthEvent(
            id=str(uuid4()),
            species=species,
            animal_id=animal_id,
            revision=(previous.revision if previous else 0) + 1,
            **body.model_dump(exclude={"correction_of"}),
            correction_of=correction,
            received_at=datetime.now(UTC),
            actor_id=principal.operator_id,
        )
        session.add(row)
        audit(
            session,
            species,
            animal_id,
            principal.operator_id,
            "birth_recorded",
            {"birth_event_id": row.id, "correction_of": correction},
        )
        session.flush()
        return birth_view(row)

    return run_operation(session, principal, key, f"birth:{species.value}:{animal_id}", body, create)
