"""Add immutable birth and lineage revisions."""

import sqlalchemy as sa

from alembic import op

revision = "0011"
down_revision = "0010"
branch_labels = None
depends_on = None


def upgrade():
    # Define this table explicitly so subsequent model changes cannot change history.
    op.create_table(
        "birth_events",
        sa.Column("id", sa.String(36), primary_key=True),
        sa.Column("species", sa.String(6), nullable=False),
        sa.Column("animal_id", sa.String(64), nullable=False),
        sa.Column("mother_id", sa.String(64)),
        sa.Column("revision", sa.Integer(), nullable=False),
        sa.Column("local_event_key", sa.String(32), nullable=False),
        sa.Column("birth_date", sa.Date(), nullable=False),
        sa.Column("precision", sa.String(16), nullable=False),
        sa.Column("sex", sa.String(16), nullable=False),
        sa.Column("breed", sa.String(120), nullable=False),
        sa.Column("notes", sa.String(1000), nullable=False),
        sa.Column("correction_of", sa.String(36), sa.ForeignKey("birth_events.id"), unique=True),
        sa.Column("actor_id", sa.String(100), nullable=False),
        sa.Column("received_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["species", "animal_id"], ["animals.species", "animals.animal_id"]),
        sa.ForeignKeyConstraint(["species", "mother_id"], ["animals.species", "animals.animal_id"]),
        sa.UniqueConstraint("species", "animal_id", "revision", name="birth_animal_revision"),
        sa.UniqueConstraint("actor_id", "local_event_key", name="birth_source_event"),
    )
    op.create_index("birth_mother", "birth_events", ["species", "mother_id"])
    if op.get_bind().dialect.name == "postgresql":
        op.execute(
            "CREATE TRIGGER birth_events_append_only BEFORE UPDATE OR DELETE ON birth_events "
            "FOR EACH ROW EXECUTE FUNCTION reject_evidence_change()"
        )
    else:
        for action in ("update", "delete"):
            op.execute(
                f"CREATE TRIGGER birth_no_{action} BEFORE {action} ON birth_events "
                "BEGIN SELECT RAISE(ABORT,'Evidence is append-only'); END"
            )


def downgrade():
    op.drop_table("birth_events")
