from uuid import uuid4

from sqlalchemy import select
from test_health import animal

from app.models.birth import BirthEvent


def test_birth_replay_correction_offspring_and_cycle(client, db_session):
    child, mother, replacement = (animal(client) for _ in range(3))
    endpoint = f"/api/v1/registry/animals/cattle/{child}/birth"
    body = {
        "local_event_key": uuid4().hex,
        "birth_date": "2025-11-01",
        "precision": "estimated",
        "sex": "female",
        "breed": "Synthetic",
        "notes": "Test only",
        "mother_id": mother,
    }
    key = {"Idempotency-Key": uuid4().hex}
    first = client.post(endpoint, json=body, headers=key)
    assert first.status_code == 201, first.text
    assert client.post(endpoint, json=body, headers=key).json() == first.json()
    assert client.post(endpoint, json={**body, "precision": "exact"}, headers=key).status_code == 409
    assert (
        client.get(f"/api/v1/registry/animals/cattle/{mother}/birth").json()["offspring"][0]["animal_id"]
        == child
    )
    cycle = client.post(
        f"/api/v1/registry/animals/cattle/{mother}/birth",
        json={
            **body,
            "mother_id": child,
            "local_event_key": uuid4().hex,
        },
        headers={"Idempotency-Key": uuid4().hex},
    )
    assert cycle.status_code == 422, cycle.text
    corrected = client.post(
        endpoint,
        json={
            **body,
            "precision": "exact",
            "mother_id": replacement,
            "local_event_key": uuid4().hex,
            "correction_of": first.json()["id"],
        },
        headers={"Idempotency-Key": uuid4().hex},
    )
    assert corrected.status_code == 201 and corrected.json()["revision"] == 2, corrected.text
    assert client.get(f"/api/v1/registry/animals/cattle/{mother}/birth").json()["offspring"] == []
    assert (
        client.get(f"/api/v1/registry/animals/cattle/{replacement}/birth").json()["offspring"][0]["animal_id"]
        == child
    )
    assert db_session.scalar(select(BirthEvent).where(BirthEvent.revision == 1)).mother_id == mother
