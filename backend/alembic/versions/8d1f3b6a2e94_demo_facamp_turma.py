"""demo: turma da FACAMP com histórico de uso para o painel da faculdade

Revision ID: 8d1f3b6a2e94
Revises: 5e2a9c4d7b18
Create Date: 2026-12-08 12:00:00

Só mexe em dados. O banco da demo no ar tinha só 2 alunos da FACAMP, então o
painel da faculdade não mostrava nada além de zeros. Esta migration cria uma
turma fictícia de 140 alunos da FACAMP (cerca de dois terços assinantes), com
assinaturas que começam ao longo dos últimos 5 meses e check-ins realistas nas
academias ativas da região, para o painel ter adesão, frequência, cursos,
semanas e meses para mostrar.

Os dados são gerados com semente fixa e datas relativas ao dia em que a
migration roda. Se a FACAMP já tiver 20 alunos ou mais, não faz nada (banco de
piloto de verdade). O downgrade apaga só os alunos criados aqui.
"""
import random
from datetime import date, datetime, timedelta
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

from app.core.security import hash_password


revision: str = '8d1f3b6a2e94'
down_revision: Union[str, None] = '5e2a9c4d7b18'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

TOTAL_STUDENTS = 140
SUBSCRIBERS = 96
MAX_PAID_PER_MONTH = 10
DOMAIN = "facamp.edu.br"
PASSWORD = "senha123"

FIRST_NAMES = [
    "Ana", "Beatriz", "Bruna", "Camila", "Carolina", "Clara", "Fernanda", "Gabriela", "Helena", "Isabela",
    "Júlia", "Laura", "Letícia", "Luana", "Manuela", "Mariana", "Natália", "Rafaela", "Sofia", "Valentina",
    "Arthur", "Bernardo", "Bruno", "Caio", "Daniel", "Eduardo", "Enzo", "Felipe", "Gabriel", "Gustavo",
    "Henrique", "João", "Leonardo", "Lucas", "Matheus", "Miguel", "Pedro", "Rafael", "Thiago", "Vinícius",
]
LAST_NAMES = [
    "Almeida", "Andrade", "Barbosa", "Barros", "Campos", "Cardoso", "Carvalho", "Castro", "Correia", "Costa",
    "Dias", "Fernandes", "Ferreira", "Freitas", "Gomes", "Lima", "Lopes", "Machado", "Martins", "Mendes",
    "Moraes", "Moreira", "Nogueira", "Oliveira", "Pereira", "Pinto", "Ramos", "Ribeiro", "Rocha", "Santos",
    "Silva", "Souza", "Teixeira", "Vieira",
]
# Cursos da FACAMP, com peso aproximado do tamanho de cada turma
COURSES = [
    ("Administração", 18), ("Economia", 12), ("Direito", 16), ("Relações Internacionais", 10),
    ("Engenharia de Produção", 10), ("Engenharia de Computação", 8), ("Ciência da Computação", 7),
    ("Publicidade e Propaganda", 9), ("Design", 6), ("Jornalismo", 4),
]
# Faixas de horário (peso): manhã cedo, almoço, fim de tarde, noite
HOUR_WEIGHTS = [((6, 7, 8), 22), ((9, 10, 11), 10), ((12, 13), 12), ((14, 15, 16, 17), 14), ((18, 19, 20), 32), ((21,), 10)]
# Seg a Dom: começo de semana mais cheio, fim de semana vazio
WEEKDAY_FACTOR = [1.25, 1.2, 1.15, 1.05, 0.8, 0.45, 0.25]


def _strip(text: str) -> str:
    table = str.maketrans("áâãàéêíóôõúçÁÂÃÉÍÓÚÇ", "aaaaeeiooouc" + "aaaeiouc")
    return text.translate(table).lower()


def _demo_people(rng: random.Random, taken: set[str]) -> list[tuple[str, str, str]]:
    people = []
    combos = [(f, l1, l2) for f in FIRST_NAMES for l1 in LAST_NAMES for l2 in LAST_NAMES if l1 != l2]
    rng.shuffle(combos)
    course_names = [c for c, _ in COURSES]
    course_weights = [w for _, w in COURSES]
    for first, middle, last in combos:
        email = f"{_strip(first)}.{_strip(last)}@{DOMAIN}"
        if email in taken:
            continue
        taken.add(email)
        course = rng.choices(course_names, weights=course_weights)[0]
        people.append((f"{first} {middle} {last}", email, course))
        if len(people) == TOTAL_STUDENTS:
            break
    return people


def _emails() -> list[str]:
    # Mesma semente do upgrade: o downgrade sabe exatamente quem apagar
    return [email for _, email, _ in _demo_people(random.Random(20261208), set())]


def upgrade() -> None:
    conn = op.get_bind()
    facamp = conn.execute(
        sa.text("SELECT id, subsidy_per_student FROM universities WHERE name = 'FACAMP'")
    ).first()
    if facamp is None:
        return
    existing = conn.execute(
        sa.text("SELECT COUNT(*) FROM students WHERE university_id = :id"), {"id": facamp.id}
    ).scalar()
    if existing >= 20:
        return
    plan = conn.execute(
        sa.text("SELECT id, tier, monthly_price FROM plans WHERE is_active = :t ORDER BY tier, id"), {"t": True}
    ).first()
    gyms = conn.execute(
        sa.text("SELECT id, address, checkin_payout_amount FROM gyms WHERE is_active = :t ORDER BY id"), {"t": True}
    ).fetchall()
    if plan is None or not gyms:
        return
    local_gyms = [g for g in gyms if "Campinas" in (g.address or "")] or list(gyms)

    rng = random.Random(20261208)
    taken = {row[0] for row in conn.execute(sa.text("SELECT email FROM students")).fetchall()}
    people = _demo_people(rng, set())
    people = [p for p in people if p[1] not in taken]

    today = date.today()
    now = datetime.now()
    password_hash = hash_password(PASSWORD)
    amount = float(plan.monthly_price) - float(facamp.subsidy_per_student or 0)

    # Adesão crescendo: mais assinaturas recentes do que antigas
    def start_offset() -> int:
        return int(150 * (1 - rng.random() ** 0.7))

    checkin_rows = []
    for i, (name, email, course) in enumerate(people):
        created = now - timedelta(days=rng.randint(10, 160), hours=rng.randint(0, 23))
        student_id = conn.execute(
            sa.text(
                "INSERT INTO students (name, email, institutional_email, email_verified_at, "
                "institutional_email_verified_at, password_hash, university, university_id, photo_url, "
                "status, weekly_goal, home_city, course, created_at) VALUES (:name, :email, :email, :ts, :ts, "
                ":ph, 'FACAMP', :ies, NULL, 'active', :goal, 'Campinas', :course, :ts) RETURNING id"
            ),
            {
                "name": name, "email": email, "ts": created, "ph": password_hash, "ies": facamp.id,
                "goal": rng.choice([2, 3, 3, 4]), "course": course,
            },
        ).scalar()

        if i >= SUBSCRIBERS:
            continue  # cadastrado, ainda sem plano

        start = today - timedelta(days=start_offset())
        roll = rng.random()
        status = "active" if roll < 0.9 else ("paused" if roll < 0.94 else "canceled")
        renewal = start
        while renewal <= today:
            renewal += timedelta(days=30)
        if status == "canceled":
            renewal -= timedelta(days=30 * rng.randint(1, 2))
            renewal = max(renewal, start + timedelta(days=30))
        conn.execute(
            sa.text(
                "INSERT INTO subscriptions (student_id, plan_id, start_date, renewal_date, amount, status) "
                "VALUES (:sid, :pid, :start, :renewal, :amount, :status)"
            ),
            {"sid": student_id, "pid": plan.id, "start": start, "renewal": renewal, "amount": amount, "status": status},
        )

        # Treinos por semana deste aluno: alguns quase não vão, a maioria 2 a 3x
        weekly = rng.choices([0.4, 1.2, 2.2, 3.0, 4.2], weights=[12, 22, 34, 22, 10])[0]
        end = today
        if status == "canceled":
            end = min(today, renewal)
        elif status == "paused":
            end = today - timedelta(days=rng.randint(15, 25))
        favorites = rng.sample(local_gyms, k=min(2, len(local_gyms)))
        day = start + timedelta(days=rng.randint(1, 4))
        while day < end:
            # Dezembro com provas e férias chegando: um pouco menos de treino
            season = 0.85 if day.month == 12 else 1.0
            if rng.random() < weekly / 7 * WEEKDAY_FACTOR[day.weekday()] * season:
                hours = rng.choices([h for h, _ in HOUR_WEIGHTS], weights=[w for _, w in HOUR_WEIGHTS])[0]
                ts = datetime.combine(day, datetime.min.time()).replace(
                    hour=rng.choice(hours), minute=rng.randint(0, 59)
                )
                if ts < now - timedelta(hours=2):
                    gym = rng.choice(favorites) if rng.random() < 0.75 else rng.choice(local_gyms)
                    rating = (
                        rng.choices([5, 4, 3, 2], weights=[55, 32, 9, 4])[0] if rng.random() < 0.55 else None
                    )
                    checkin_rows.append((student_id, gym, ts, rating))
            day += timedelta(days=1)

    # Teto de visitas pagas por aluno no mês, em ordem cronológica
    paid: dict[tuple[int, str], int] = {}
    payload = []
    for student_id, gym, ts, rating in sorted(checkin_rows, key=lambda r: r[2]):
        key = (student_id, ts.strftime("%Y-%m"))
        is_paid = paid.get(key, 0) < MAX_PAID_PER_MONTH
        if is_paid:
            paid[key] = paid.get(key, 0) + 1
        payload.append(
            {
                "sid": student_id, "gid": gym.id, "ts": ts, "tier": plan.tier,
                "amount": float(gym.checkin_payout_amount) if is_paid else 0.0, "paid": is_paid,
                "validated": ts + timedelta(minutes=rng.randint(1, 5)), "rating": rating,
            }
        )
    if payload:
        conn.execute(
            sa.text(
                "INSERT INTO checkins (student_id, gym_id, timestamp, plan_tier_at_checkin, "
                "payout_amount_recorded, is_paid, validated_at, rating) "
                "VALUES (:sid, :gid, :ts, :tier, :amount, :paid, :validated, :rating)"
            ),
            payload,
        )


def downgrade() -> None:
    conn = op.get_bind()
    emails = _emails()
    ids = [
        row[0]
        for row in conn.execute(
            # Só quem tem a cara da turma de demo: FACAMP, Campinas, sem foto
            sa.text(
                "SELECT id FROM students WHERE email IN :emails AND university = 'FACAMP' "
                "AND home_city = 'Campinas' AND photo_url IS NULL"
            ).bindparams(
                sa.bindparam("emails", expanding=True)
            ),
            {"emails": emails},
        ).fetchall()
    ]
    if not ids:
        return
    for table in ("checkins", "subscriptions", "favorite_gyms"):
        conn.execute(
            sa.text(f"DELETE FROM {table} WHERE student_id IN :ids").bindparams(sa.bindparam("ids", expanding=True)),
            {"ids": ids},
        )
    conn.execute(
        sa.text("DELETE FROM students WHERE id IN :ids").bindparams(sa.bindparam("ids", expanding=True)),
        {"ids": ids},
    )
