"""conta de demonstração passa a ser Felipe Furlan, da FACAMP

Revision ID: 0b7d3e5f9a21
Revises: c4e7a2d9f1b3
Create Date: 2026-12-02 12:00:00

Só mexe em dados. O seed só roda com o banco vazio, então sem esta migration
a demo no ar continuaria com o João (Unicamp) até alguém resetar o banco.
Se o João não existir (banco novo, já semeado com o Felipe), não faz nada.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = '0b7d3e5f9a21'
down_revision: Union[str, None] = 'c4e7a2d9f1b3'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

OLD_EMAIL = "joao.silva@dac.unicamp.br"
NEW_EMAIL = "felipe.furlan@facamp.edu.br"


def upgrade() -> None:
    conn = op.get_bind()
    if conn.execute(sa.text("SELECT 1 FROM students WHERE email = :e"), {"e": NEW_EMAIL}).first():
        return
    facamp = conn.execute(sa.text("SELECT id FROM universities WHERE name = 'FACAMP'")).first()
    conn.execute(
        sa.text(
            "UPDATE students SET name = 'Felipe Furlan', email = :new, institutional_email = :new, "
            "university = 'FACAMP', university_id = :ies, photo_url = NULL "
            "WHERE email = :old"
        ),
        {"new": NEW_EMAIL, "old": OLD_EMAIL, "ies": facamp[0] if facamp else None},
    )


def downgrade() -> None:
    conn = op.get_bind()
    if conn.execute(sa.text("SELECT 1 FROM students WHERE email = :e"), {"e": OLD_EMAIL}).first():
        return
    unicamp = conn.execute(sa.text("SELECT id FROM universities WHERE name = 'Unicamp'")).first()
    conn.execute(
        sa.text(
            "UPDATE students SET name = 'João Silva', email = :old, institutional_email = :old, "
            "university = 'Unicamp', university_id = :ies "
            "WHERE email = :new"
        ),
        {"new": NEW_EMAIL, "old": OLD_EMAIL, "ies": unicamp[0] if unicamp else None},
    )
