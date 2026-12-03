"""demo no ar passa a ter só o Plano UniHub (R$ 130) e o login da FACAMP no painel

Revision ID: 5e2a9c4d7b18
Revises: 0b7d3e5f9a21
Create Date: 2026-12-03 18:00:00

Só mexe em dados. O seed só roda com o banco vazio, então o banco da demo no ar
ainda tinha os 7 planos antigos (Plano 1 a Plano 7) e não tinha o login da FACAMP
no portal da IES. Esta migration alinha esse banco ao plano de negócio do TCC sem
apagar nada além dos planos 2 a 7:

- fica um plano só, "Plano UniHub", de R$ 130 por mês, com todas as academias;
- todas as assinaturas passam para ele, com o valor de R$ 130 menos o subsídio da IES;
- todas as academias aceitam o plano (tier mínimo 1) e recebem R$ 8 por check-in;
- a FACAMP ganha o login programa@facamp.edu.br / facamp123 no painel, se ainda não tiver.

Num banco novo (já semeado com o plano único e o login da FACAMP) não faz nada.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

from app.core.security import hash_password


revision: str = '5e2a9c4d7b18'
down_revision: Union[str, None] = '0b7d3e5f9a21'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

PLAN_NAME = "Plano UniHub"
PLAN_PRICE = 130
PAYOUT_PER_VISIT = 8
ALL_CATEGORIES = ["musculação", "funcional", "corrida", "pilates", "yoga", "crossfit", "natação", "spinning"]
PLAN_DESCRIPTION = (
    "Acesso a todas as academias e estúdios parceiros perto do campus e da sua cidade, sem fidelidade."
)
IES_EMAIL = "programa@facamp.edu.br"
IES_PASSWORD = "facamp123"


def _single_plan(conn) -> None:
    plans = conn.execute(sa.text("SELECT id, name FROM plans ORDER BY tier, id")).fetchall()
    if not plans or (len(plans) == 1 and plans[0].name == PLAN_NAME):
        return
    keep_id = plans[0].id

    conn.execute(
        sa.text(
            "UPDATE plans SET name = :name, monthly_price = :price, tier = 1, color = '#FF5A1F', "
            "included_categories = :cats, benefits_description = :desc, has_running_coach = :false, "
            "is_active = :true, all_gyms = :true, gym_ids = :empty, max_checkins_per_month = NULL, "
            "max_checkins_per_day = NULL, allowed_from = NULL, allowed_until = NULL, "
            "restrictions_note = '' WHERE id = :id"
        ).bindparams(sa.bindparam("cats", type_=sa.JSON), sa.bindparam("empty", type_=sa.JSON)),
        {
            "name": PLAN_NAME, "price": PLAN_PRICE, "cats": ALL_CATEGORIES,
            "desc": PLAN_DESCRIPTION, "false": False, "true": True, "empty": [], "id": keep_id,
        },
    )
    # Valor da assinatura = plano cheio menos o subsídio da IES do aluno
    conn.execute(
        sa.text(
            "UPDATE subscriptions SET plan_id = :id, amount = :price - COALESCE(("
            "  SELECT u.subsidy_per_student FROM students s JOIN universities u ON u.id = s.university_id"
            "  WHERE s.id = subscriptions.student_id), 0)"
        ),
        {"id": keep_id, "price": PLAN_PRICE},
    )
    conn.execute(sa.text("DELETE FROM plans WHERE id <> :id"), {"id": keep_id})
    conn.execute(
        sa.text("UPDATE gyms SET min_plan_tier = 1, checkin_payout_amount = :payout"),
        {"payout": PAYOUT_PER_VISIT},
    )


def _facamp_login(conn) -> None:
    if conn.execute(sa.text("SELECT 1 FROM universities WHERE email = :e"), {"e": IES_EMAIL}).first():
        return
    conn.execute(
        sa.text(
            "UPDATE universities SET email = :e, password_hash = :h "
            "WHERE name = 'FACAMP' AND email IS NULL"
        ),
        {"e": IES_EMAIL, "h": hash_password(IES_PASSWORD)},
    )


def upgrade() -> None:
    conn = op.get_bind()
    _single_plan(conn)
    _facamp_login(conn)


def downgrade() -> None:
    # Só dados; os planos antigos não voltam.
    pass
