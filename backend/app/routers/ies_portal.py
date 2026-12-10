from collections import Counter, defaultdict
from datetime import date, datetime, timedelta

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session, joinedload

from app.core.database import get_db
from app.core.security import get_current_university
from app.models import CheckIn, Plan, Student, University
from app.services import payout_service

router = APIRouter(prefix="/ies/me", tags=["Portal da IES"])


class UniversityMeOut(BaseModel):
    id: int
    name: str
    email: str
    email_domains: list[str]
    monthly_fee: float
    fee_per_student: float
    subsidy_per_student: float


class InvoiceOut(BaseModel):
    """O que a IES paga ao UniHub no mês."""

    monthly_fee: float  # taxa fixa do contrato
    per_student_fees: float  # taxa por aluno que assina × assinantes
    subsidies: float  # subsídio × assinantes
    total: float


class TopGymOut(BaseModel):
    gym_name: str
    checkins: int
    students: int = 0  # alunos diferentes que treinaram lá no mês


class WeekPoint(BaseModel):
    week_start: date  # segunda-feira da semana
    checkins: int
    students: int  # alunos diferentes que treinaram na semana


class MonthPoint(BaseModel):
    month: str  # "YYYY-MM"
    subscribers: int  # assinaturas vigentes no fim do mês (ou hoje, no mês corrente)
    active_users: int  # alunos que treinaram ao menos uma vez no mês
    checkins: int


class LabeledCount(BaseModel):
    label: str
    count: int


class CourseRow(BaseModel):
    course: str
    registered: int
    subscribers: int
    active_30d: int  # treinaram nos últimos 30 dias
    checkins_30d: int


class UniversityInsightsOut(BaseModel):
    """Engajamento dos alunos numa janela móvel de 30 dias (não zera no dia 1º)."""

    window_days: int
    checkins_30d: int
    active_30d: int  # assinantes que treinaram na janela
    frequent_30d: int  # assinantes com 8+ treinos na janela (2x por semana ou mais)
    visits_per_active_30d: float
    new_subscribers_30d: int
    retention_rate: float | None  # dos ativos nos 30 dias anteriores, quantos seguiram treinando
    avg_rating: float | None  # nota média que os alunos deram às visitas (1 a 5)
    ratings_count: int
    cost_per_active_student: float | None  # fatura do mês ÷ alunos ativos
    cost_per_checkin: float | None  # fatura do mês ÷ treinos da janela
    plan_price: float  # preço cheio do plano
    student_price: float  # o que o aluno paga, já com o subsídio
    frequency: list[LabeledCount]  # assinantes por faixa de treinos na janela
    weekdays: list[LabeledCount]  # treinos por dia da semana (seg a dom)
    periods: list[LabeledCount]  # treinos por período do dia
    modalities: list[LabeledCount]  # treinos pela modalidade principal da academia
    courses: list[CourseRow]
    top_gyms: list[TopGymOut]  # academias mais usadas na janela
    weekly: list[WeekPoint]  # últimas 12 semanas
    monthly: list[MonthPoint]  # últimos 6 meses


class UniversityOverviewOut(BaseModel):
    reference_month: str
    registered_students: int  # cadastrados com o e-mail da IES
    subscribers: int  # com assinatura ativa (é sobre eles que a IES paga)
    active_users: int  # assinantes que treinaram ao menos uma vez no mês
    month_checkins: int
    visits_per_active_user: float
    invoice: InvoiceOut
    top_gyms: list[TopGymOut]
    insights: UniversityInsightsOut | None = None


class UniversityStudentRow(BaseModel):
    id: int
    name: str
    email: str
    subscription_status: str | None
    month_checkins: int
    last_checkin: datetime | None


@router.get("", response_model=UniversityMeOut)
def get_me(university: University = Depends(get_current_university)):
    return UniversityMeOut(
        id=university.id,
        name=university.name,
        email=university.email,
        email_domains=university.email_domains,
        monthly_fee=float(university.monthly_fee),
        fee_per_student=float(university.fee_per_student),
        subsidy_per_student=float(university.subsidy_per_student),
    )


def _students(db: Session, university: University) -> list[Student]:
    return db.scalars(
        select(Student)
        .options(joinedload(Student.subscriptions))
        .where(Student.university_id == university.id)
        .order_by(Student.name)
    ).unique().all()


def _month_checkins(db: Session, student_ids: list[int], reference_month: str) -> list[CheckIn]:
    if not student_ids:
        return []
    start, end = payout_service.month_bounds(reference_month)
    return db.scalars(
        select(CheckIn)
        .options(joinedload(CheckIn.gym))
        .where(CheckIn.student_id.in_(student_ids), CheckIn.timestamp >= start, CheckIn.timestamp < end)
    ).all()


WEEKDAYS = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
FREQUENT_VISITS = 8  # 8 treinos em 30 dias ≈ 2 por semana


def _period(hour: int) -> str:
    if hour < 12:
        return "Manhã"
    if hour < 18:
        return "Tarde"
    return "Noite"


def _frequency_bucket(visits: int) -> str:
    if visits == 0:
        return "Não treinou"
    if visits <= 3:
        return "1 a 3"
    if visits <= 7:
        return "4 a 7"
    if visits <= 11:
        return "8 a 11"
    return "12 ou mais"


def _month_key(d: date, back: int) -> str:
    y, m = d.year, d.month - back
    while m <= 0:
        m += 12
        y -= 1
    return f"{y:04d}-{m:02d}"


def _subscribed_at(sub, when: date) -> bool:
    """Assinatura vigente em `when`. Sem data de cancelamento no modelo, uma
    assinatura cancelada conta até a última renovação."""
    if sub.start_date > when:
        return False
    if sub.status == "canceled":
        return sub.renewal_date > when
    return True


def _insights(
    db: Session, university: University, students: list[Student], subscribers: list[Student], invoice_total: float
) -> UniversityInsightsOut:
    today = date.today()
    now = datetime.now()
    window_start = now - timedelta(days=30)
    prev_start = now - timedelta(days=60)
    weeks_start = datetime.combine(today - timedelta(days=today.weekday() + 7 * 11), datetime.min.time())
    months = [_month_key(today, k) for k in range(5, -1, -1)]
    history_start = min(weeks_start, payout_service.month_bounds(months[0])[0], prev_start)

    ids = [s.id for s in students]
    checkins = (
        db.scalars(
            select(CheckIn)
            .options(joinedload(CheckIn.gym))
            .where(CheckIn.student_id.in_(ids), CheckIn.timestamp >= history_start)
        ).all()
        if ids
        else []
    )
    recent = [c for c in checkins if c.timestamp >= window_start]
    previous = [c for c in checkins if prev_start <= c.timestamp < window_start]

    subscriber_ids = {s.id for s in subscribers}
    visits = Counter(c.student_id for c in recent)
    active_ids = {sid for sid in visits if sid in subscriber_ids}
    frequent = sum(1 for sid in active_ids if visits[sid] >= FREQUENT_VISITS)
    previous_active = {c.student_id for c in previous}
    retention = (
        round(len(previous_active & set(visits)) / len(previous_active), 3) if previous_active else None
    )

    ratings = [c.rating for c in recent if c.rating]
    freq_counter = Counter(_frequency_bucket(visits.get(sid, 0)) for sid in subscriber_ids)
    freq_order = ["Não treinou", "1 a 3", "4 a 7", "8 a 11", "12 ou mais"]

    weekday_counter = Counter(c.timestamp.weekday() for c in recent)
    period_counter = Counter(_period(c.timestamp.hour) for c in recent)
    gym_counter = Counter(c.gym.name for c in recent)
    gym_students: dict[str, set] = defaultdict(set)
    for c in recent:
        gym_students[c.gym.name].add(c.student_id)
    modality_counter = Counter(
        (c.gym.modalities[0] if c.gym.modalities else "outros").capitalize() for c in recent
    )

    # Adesão e uso por curso
    by_course: dict[str, dict] = defaultdict(lambda: {"registered": 0, "subscribers": 0, "active": 0, "checkins": 0})
    for s in students:
        row = by_course[s.course or "Não informado"]
        row["registered"] += 1
        if s.id in subscriber_ids:
            row["subscribers"] += 1
        if s.id in active_ids:
            row["active"] += 1
        row["checkins"] += visits.get(s.id, 0)
    courses = sorted(
        (
            CourseRow(
                course=name,
                registered=r["registered"],
                subscribers=r["subscribers"],
                active_30d=r["active"],
                checkins_30d=r["checkins"],
            )
            for name, r in by_course.items()
        ),
        key=lambda r: (-r.subscribers, -r.checkins_30d, r.course),
    )

    # Últimas 12 semanas
    week_checkins: Counter = Counter()
    week_students: dict[date, set] = defaultdict(set)
    for c in checkins:
        if c.timestamp >= weeks_start:
            wk = c.timestamp.date() - timedelta(days=c.timestamp.weekday())
            week_checkins[wk] += 1
            week_students[wk].add(c.student_id)
    weekly = []
    for k in range(12):
        wk = weeks_start.date() + timedelta(days=7 * k)
        weekly.append(WeekPoint(week_start=wk, checkins=week_checkins[wk], students=len(week_students[wk])))

    # Últimos 6 meses
    all_subs = [sub for s in students for sub in s.subscriptions]
    monthly = []
    for month in months:
        start, end = payout_service.month_bounds(month)
        in_month = [c for c in checkins if start <= c.timestamp < end]
        ref_day = min(today, (end - timedelta(days=1)).date())
        subscribed = {sub.student_id for sub in all_subs if _subscribed_at(sub, ref_day)}
        monthly.append(
            MonthPoint(
                month=month,
                subscribers=len(subscribed),
                active_users=len({c.student_id for c in in_month}),
                checkins=len(in_month),
            )
        )

    new_subs = sum(1 for sub in all_subs if sub.start_date >= (today - timedelta(days=30)))

    plan = db.scalar(select(Plan).where(Plan.is_active.is_(True)).order_by(Plan.tier, Plan.id))
    plan_price = float(plan.monthly_price) if plan else 0.0
    student_price = max(plan_price - float(university.subsidy_per_student), 0.0)

    return UniversityInsightsOut(
        window_days=30,
        checkins_30d=len(recent),
        active_30d=len(active_ids),
        frequent_30d=frequent,
        visits_per_active_30d=round(sum(visits[s] for s in active_ids) / len(active_ids), 1) if active_ids else 0,
        new_subscribers_30d=new_subs,
        retention_rate=retention,
        avg_rating=round(sum(ratings) / len(ratings), 1) if ratings else None,
        ratings_count=len(ratings),
        cost_per_active_student=round(invoice_total / len(active_ids), 2) if active_ids else None,
        cost_per_checkin=round(invoice_total / len(recent), 2) if recent else None,
        plan_price=plan_price,
        student_price=student_price,
        frequency=[LabeledCount(label=b, count=freq_counter.get(b, 0)) for b in freq_order],
        weekdays=[LabeledCount(label=WEEKDAYS[i], count=weekday_counter.get(i, 0)) for i in range(7)],
        periods=[LabeledCount(label=p, count=period_counter.get(p, 0)) for p in ("Manhã", "Tarde", "Noite")],
        modalities=[LabeledCount(label=m, count=n) for m, n in modality_counter.most_common(6)],
        courses=courses,
        top_gyms=[
            TopGymOut(gym_name=name, checkins=n, students=len(gym_students[name]))
            for name, n in gym_counter.most_common(6)
        ],
        weekly=weekly,
        monthly=monthly,
    )


@router.get("/overview", response_model=UniversityOverviewOut)
def get_overview(university: University = Depends(get_current_university), db: Session = Depends(get_db)):
    """Visão do mês para a faculdade: adesão, uso, engajamento e quanto ela paga."""
    reference_month = date.today().strftime("%Y-%m")
    students = _students(db, university)
    subscribers = [s for s in students if s.active_subscription and s.active_subscription.status == "active"]

    checkins = _month_checkins(db, [s.id for s in students], reference_month)
    subscriber_ids = {s.id for s in subscribers}
    active_users = len({c.student_id for c in checkins if c.student_id in subscriber_ids})

    n = len(subscribers)
    per_student_fees = float(university.fee_per_student) * n
    subsidies = float(university.subsidy_per_student) * n
    monthly_fee = float(university.monthly_fee)
    total = monthly_fee + per_student_fees + subsidies

    by_gym = Counter(c.gym.name for c in checkins)
    students_by_gym: dict[str, set] = defaultdict(set)
    for c in checkins:
        students_by_gym[c.gym.name].add(c.student_id)
    return UniversityOverviewOut(
        reference_month=reference_month,
        registered_students=len(students),
        subscribers=n,
        active_users=active_users,
        month_checkins=len(checkins),
        visits_per_active_user=round(len(checkins) / active_users, 1) if active_users else 0,
        invoice=InvoiceOut(
            monthly_fee=monthly_fee,
            per_student_fees=per_student_fees,
            subsidies=subsidies,
            total=total,
        ),
        top_gyms=[
            TopGymOut(gym_name=name, checkins=count, students=len(students_by_gym[name]))
            for name, count in by_gym.most_common(5)
        ],
        insights=_insights(db, university, students, subscribers, total),
    )


@router.get("/students", response_model=list[UniversityStudentRow])
def list_students(university: University = Depends(get_current_university), db: Session = Depends(get_db)):
    """Alunos da IES no programa, com o uso no mês corrente."""
    students = _students(db, university)
    checkins = _month_checkins(db, [s.id for s in students], date.today().strftime("%Y-%m"))
    counts = Counter(c.student_id for c in checkins)

    last_by_student = dict(
        db.execute(
            select(CheckIn.student_id, CheckIn.timestamp)
            .where(CheckIn.student_id.in_([s.id for s in students]))
            .order_by(CheckIn.timestamp)
        ).all()
    ) if students else {}

    rows = []
    for s in students:
        sub = s.active_subscription
        rows.append(
            UniversityStudentRow(
                id=s.id,
                name=s.name,
                email=s.email,
                subscription_status=sub.status if sub else None,
                month_checkins=counts.get(s.id, 0),
                last_checkin=last_by_student.get(s.id),
            )
        )
    return rows
