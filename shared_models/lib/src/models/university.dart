/// Faculdade conveniada logada no portal da IES (painel).
class UniversityProfile {
  final int id;
  final String name;
  final String email;
  final List<String> emailDomains;
  final double monthlyFee;
  final double feePerStudent;
  final double subsidyPerStudent;

  const UniversityProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.emailDomains,
    required this.monthlyFee,
    required this.feePerStudent,
    required this.subsidyPerStudent,
  });

  factory UniversityProfile.fromJson(Map<String, dynamic> json) =>
      UniversityProfile(
        id: json['id'] as int,
        name: json['name'] as String,
        email: json['email'] as String,
        emailDomains: (json['email_domains'] as List).cast<String>(),
        monthlyFee: (json['monthly_fee'] as num).toDouble(),
        feePerStudent: (json['fee_per_student'] as num).toDouble(),
        subsidyPerStudent: (json['subsidy_per_student'] as num).toDouble(),
      );
}

/// Fatura do mês: o que a IES paga ao UniHub.
class UniversityInvoice {
  final double monthlyFee;
  final double perStudentFees;
  final double subsidies;
  final double total;

  const UniversityInvoice({
    required this.monthlyFee,
    required this.perStudentFees,
    required this.subsidies,
    required this.total,
  });

  factory UniversityInvoice.fromJson(Map<String, dynamic> json) =>
      UniversityInvoice(
        monthlyFee: (json['monthly_fee'] as num).toDouble(),
        perStudentFees: (json['per_student_fees'] as num).toDouble(),
        subsidies: (json['subsidies'] as num).toDouble(),
        total: (json['total'] as num).toDouble(),
      );
}

class UniversityOverview {
  final String referenceMonth;
  final int registeredStudents;
  final int subscribers;
  final int activeUsers;
  final int monthCheckins;
  final double visitsPerActiveUser;
  final UniversityInvoice invoice;
  final List<({String gymName, int checkins})> topGyms;
  final UniversityInsights? insights;

  const UniversityOverview({
    required this.referenceMonth,
    required this.registeredStudents,
    required this.subscribers,
    required this.activeUsers,
    required this.monthCheckins,
    required this.visitsPerActiveUser,
    required this.invoice,
    required this.topGyms,
    this.insights,
  });

  factory UniversityOverview.fromJson(Map<String, dynamic> json) =>
      UniversityOverview(
        referenceMonth: json['reference_month'] as String,
        registeredStudents: json['registered_students'] as int,
        subscribers: json['subscribers'] as int,
        activeUsers: json['active_users'] as int,
        monthCheckins: json['month_checkins'] as int,
        visitsPerActiveUser: (json['visits_per_active_user'] as num).toDouble(),
        invoice: UniversityInvoice.fromJson(
          json['invoice'] as Map<String, dynamic>,
        ),
        topGyms: [
          for (final g in json['top_gyms'] as List)
            (
              gymName: (g as Map<String, dynamic>)['gym_name'] as String,
              checkins: g['checkins'] as int,
            ),
        ],
        insights: json['insights'] == null
            ? null
            : UniversityInsights.fromJson(
                json['insights'] as Map<String, dynamic>,
              ),
      );
}

/// Contagem com rótulo (faixa de frequência, dia da semana, período, modalidade).
typedef LabeledCount = ({String label, int count});

List<LabeledCount> _labeled(dynamic list) => [
  for (final e in list as List)
    (
      label: (e as Map<String, dynamic>)['label'] as String,
      count: e['count'] as int,
    ),
];

class UniversityCourseRow {
  final String course;
  final int registered;
  final int subscribers;
  final int active30d;
  final int checkins30d;

  const UniversityCourseRow({
    required this.course,
    required this.registered,
    required this.subscribers,
    required this.active30d,
    required this.checkins30d,
  });

  factory UniversityCourseRow.fromJson(Map<String, dynamic> json) =>
      UniversityCourseRow(
        course: json['course'] as String,
        registered: json['registered'] as int,
        subscribers: json['subscribers'] as int,
        active30d: json['active_30d'] as int,
        checkins30d: json['checkins_30d'] as int,
      );
}

/// Engajamento dos alunos numa janela móvel de 30 dias.
class UniversityInsights {
  final int windowDays;
  final int checkins30d;
  final int active30d;
  final int frequent30d;
  final double visitsPerActive30d;
  final int newSubscribers30d;
  final double? retentionRate;
  final double? avgRating;
  final int ratingsCount;
  final double? costPerActiveStudent;
  final double? costPerCheckin;
  final double planPrice;
  final double studentPrice;
  final List<LabeledCount> frequency;
  final List<LabeledCount> weekdays;
  final List<LabeledCount> periods;
  final List<LabeledCount> modalities;
  final List<UniversityCourseRow> courses;
  final List<({String gymName, int checkins, int students})> topGyms;
  final List<({DateTime weekStart, int checkins, int students})> weekly;
  final List<({String month, int subscribers, int activeUsers, int checkins})>
  monthly;

  const UniversityInsights({
    required this.windowDays,
    required this.checkins30d,
    required this.active30d,
    required this.frequent30d,
    required this.visitsPerActive30d,
    required this.newSubscribers30d,
    this.retentionRate,
    this.avgRating,
    required this.ratingsCount,
    this.costPerActiveStudent,
    this.costPerCheckin,
    required this.planPrice,
    required this.studentPrice,
    required this.frequency,
    required this.weekdays,
    required this.periods,
    required this.modalities,
    required this.courses,
    required this.topGyms,
    required this.weekly,
    required this.monthly,
  });

  factory UniversityInsights.fromJson(Map<String, dynamic> json) =>
      UniversityInsights(
        windowDays: json['window_days'] as int,
        checkins30d: json['checkins_30d'] as int,
        active30d: json['active_30d'] as int,
        frequent30d: json['frequent_30d'] as int,
        visitsPerActive30d: (json['visits_per_active_30d'] as num).toDouble(),
        newSubscribers30d: json['new_subscribers_30d'] as int,
        retentionRate: (json['retention_rate'] as num?)?.toDouble(),
        avgRating: (json['avg_rating'] as num?)?.toDouble(),
        ratingsCount: json['ratings_count'] as int,
        costPerActiveStudent: (json['cost_per_active_student'] as num?)
            ?.toDouble(),
        costPerCheckin: (json['cost_per_checkin'] as num?)?.toDouble(),
        planPrice: (json['plan_price'] as num).toDouble(),
        studentPrice: (json['student_price'] as num).toDouble(),
        frequency: _labeled(json['frequency']),
        weekdays: _labeled(json['weekdays']),
        periods: _labeled(json['periods']),
        modalities: _labeled(json['modalities']),
        courses: [
          for (final c in json['courses'] as List)
            UniversityCourseRow.fromJson(c as Map<String, dynamic>),
        ],
        topGyms: [
          for (final g in json['top_gyms'] as List)
            (
              gymName: (g as Map<String, dynamic>)['gym_name'] as String,
              checkins: g['checkins'] as int,
              students: (g['students'] as int?) ?? 0,
            ),
        ],
        weekly: [
          for (final w in json['weekly'] as List)
            (
              weekStart: DateTime.parse(
                (w as Map<String, dynamic>)['week_start'] as String,
              ),
              checkins: w['checkins'] as int,
              students: w['students'] as int,
            ),
        ],
        monthly: [
          for (final m in json['monthly'] as List)
            (
              month: (m as Map<String, dynamic>)['month'] as String,
              subscribers: m['subscribers'] as int,
              activeUsers: m['active_users'] as int,
              checkins: m['checkins'] as int,
            ),
        ],
      );
}

class UniversityStudentRow {
  final int id;
  final String name;
  final String email;
  final String? subscriptionStatus; // active | paused | null
  final int monthCheckins;
  final DateTime? lastCheckin;

  const UniversityStudentRow({
    required this.id,
    required this.name,
    required this.email,
    this.subscriptionStatus,
    required this.monthCheckins,
    this.lastCheckin,
  });

  factory UniversityStudentRow.fromJson(Map<String, dynamic> json) =>
      UniversityStudentRow(
        id: json['id'] as int,
        name: json['name'] as String,
        email: json['email'] as String,
        subscriptionStatus: json['subscription_status'] as String?,
        monthCheckins: json['month_checkins'] as int,
        lastCheckin: json['last_checkin'] == null
            ? null
            : DateTime.parse(json['last_checkin'] as String),
      );
}
