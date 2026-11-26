"""Store immutable revisions of human muzzle annotations."""

import sqlalchemy as sa

from alembic import op

revision = "0010"
down_revision = "0009"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "muzzle_annotations",
        sa.Column("id", sa.String(36), primary_key=True),
        sa.Column("capture_id", sa.String(36), sa.ForeignKey("captures.id"), nullable=False),
        sa.Column("revision", sa.Integer(), nullable=False),
        sa.Column("box", sa.JSON(), nullable=False),
        sa.Column("original_sha256", sa.String(64), nullable=False),
        sa.Column("actor_id", sa.String(100), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.UniqueConstraint("capture_id", "revision", name="muzzle_capture_revision"),
    )
    op.create_index("ix_muzzle_annotations_capture_id", "muzzle_annotations", ["capture_id"])
    if op.get_bind().dialect.name == "postgresql":
        op.execute(
            "CREATE TRIGGER muzzle_annotations_append_only BEFORE UPDATE OR DELETE ON muzzle_annotations "
            "FOR EACH ROW EXECUTE FUNCTION reject_evidence_change()"
        )
    else:
        for action in ("update", "delete"):
            op.execute(
                f"CREATE TRIGGER muzzle_annotations_no_{action} BEFORE {action} ON muzzle_annotations "
                "BEGIN SELECT RAISE(ABORT,'Evidence is append-only'); END"
            )


def downgrade():
    op.drop_table("muzzle_annotations")
