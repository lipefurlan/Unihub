import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_models/shared_models.dart';

import '../providers.dart';
import '../widgets/common.dart';

/// Portal da faculdade: adesão, engajamento, hábitos e o investimento do mês.
class IesOverviewScreen extends ConsumerWidget {
  const IesOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(iesOverviewProvider);
    final university = ref.watch(sessionProvider).value?.university;

    return overviewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          '$e',
          style: const TextStyle(color: UniHubColors.textSecondary),
        ),
      ),
      data: (o) {
        final ins = o.insights;
        final adoption = _ratio(o.subscribers, o.registeredStudents);
        return ListView(
          padding: pagePadding(context),
          children: [
            PageTitle(
              'Visão geral',
              subtitle:
                  'Programa de bem-estar da ${university?.name ?? 'faculdade'}: adesão, uso e investimento',
              action: IconButton(
                onPressed: () {
                  ref.invalidate(iesOverviewProvider);
                  ref.invalidate(iesStudentsProvider);
                },
                icon: const Icon(
                  LucideIcons.refreshCw,
                  size: 18,
                  color: UniHubColors.textSecondary,
                ),
                tooltip: 'Atualizar',
              ),
            ),
            const SizedBox(height: UniHubSpacing.x8),
            MetricRow(
              children: [
                MetricBlock(
                  label: 'Cadastrados',
                  value: '${o.registeredStudents}',
                  detail: 'com o e-mail da faculdade',
                ),
                MetricBlock(
                  label: 'Assinantes',
                  value: '${o.subscribers}',
                  detail: ins != null && ins.newSubscribers30d > 0
                      ? '${_pct(adoption)} dos cadastrados, +${ins.newSubscribers30d} em 30 dias'
                      : '${_pct(adoption)} dos cadastrados',
                ),
                MetricBlock(
                  label: 'Treinaram em 30 dias',
                  value: '${ins?.active30d ?? o.activeUsers}',
                  detail: ins == null
                      ? '${_dec(o.visitsPerActiveUser)} visitas por aluno ativo'
                      : '${_pct(_ratio(ins.active30d, o.subscribers))} dos assinantes',
                ),
                MetricBlock(
                  label: 'Fatura do mês',
                  value: formatBRL(o.invoice.total),
                  detail: 'detalhe em Investimento',
                  highlight: true,
                ),
              ],
            ),
            if (ins != null) ...[
              const SizedBox(height: UniHubSpacing.x8),
              MetricRow(
                children: [
                  MetricBlock(
                    label: 'Treinos em 30 dias',
                    value: '${ins.checkins30d}',
                    detail:
                        '${_dec(ins.visitsPerActive30d)} por aluno ativo, ${_dec(ins.visitsPerActive30d / 30 * 7)} por semana',
                  ),
                  MetricBlock(
                    label: 'Treinam 2x por semana',
                    value: '${ins.frequent30d}',
                    detail:
                        '${_pct(_ratio(ins.frequent30d, o.subscribers))} dos assinantes, 8 treinos ou mais',
                  ),
                  MetricBlock(
                    label: 'Seguiram treinando',
                    value: ins.retentionRate == null
                        ? '—'
                        : _pct(ins.retentionRate!),
                    detail: 'de quem treinou nos 30 dias anteriores',
                  ),
                  MetricBlock(
                    label: 'Nota das academias',
                    value: ins.avgRating == null
                        ? '—'
                        : '${_dec(ins.avgRating!)} de 5',
                    detail: '${ins.ratingsCount} avaliações dos alunos',
                  ),
                ],
              ),
              _Section(
                title: 'Evolução do programa',
                subtitle: 'Treinos por semana e alunos no programa mês a mês',
                child: _SideBySide(
                  children: [
                    _Panel(
                      title: 'Treinos por semana',
                      subtitle:
                          'últimas 12 semanas, a atual ainda em andamento',
                      child: SizedBox(
                        height: 220,
                        child: _CountBarChart(
                          labels: [
                            for (final w in ins.weekly)
                              '${w.weekStart.day.toString().padLeft(2, '0')}/${w.weekStart.month.toString().padLeft(2, '0')}',
                          ],
                          values: [for (final w in ins.weekly) w.checkins],
                          tooltip: (i) =>
                              'Semana de ${formatDate(ins.weekly[i].weekStart)}\n${ins.weekly[i].checkins} treinos, ${ins.weekly[i].students} alunos',
                          highlightLast: true,
                          labelEvery: 2,
                        ),
                      ),
                    ),
                    _Panel(
                      title: 'Assinantes e alunos que treinaram',
                      subtitle: 'últimos 6 meses, o atual ainda em andamento',
                      legend: const [
                        (UniHubColors.accent, 'Assinantes'),
                        (UniHubColors.textPrimary, 'Treinaram no mês'),
                      ],
                      child: SizedBox(
                        height: 220,
                        child: _MonthlyChart(data: ins.monthly),
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Frequência e hábitos',
                subtitle:
                    'Últimos 30 dias, sempre agregado: a faculdade nunca vê horário ou local de um aluno',
                child: _SideBySide(
                  children: [
                    _Panel(
                      title: 'Assinantes por número de treinos',
                      child: _BarList(
                        items: ins.frequency,
                        suffix: (n) => n == 1 ? 'aluno' : 'alunos',
                        highlightMax: true,
                      ),
                    ),
                    _Panel(
                      title: 'Dias da semana',
                      child: SizedBox(
                        height: 180,
                        child: _CountBarChart(
                          labels: [for (final d in ins.weekdays) d.label],
                          values: [for (final d in ins.weekdays) d.count],
                          tooltip: (i) =>
                              '${ins.weekdays[i].label}: ${ins.weekdays[i].count} treinos',
                        ),
                      ),
                    ),
                    _Panel(
                      title: 'Período do dia',
                      child: _BarList(
                        items: ins.periods,
                        suffix: (_) => 'treinos',
                        highlightMax: true,
                        showShare: true,
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Adesão por curso',
                subtitle:
                    'Ajuda a saber onde divulgar o benefício e quais cursos já abraçaram o programa',
                child: ResponsiveTable(
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('CURSO')),
                      DataColumn(label: Text('CADASTRADOS'), numeric: true),
                      DataColumn(label: Text('ASSINANTES'), numeric: true),
                      DataColumn(label: Text('ADESÃO'), numeric: true),
                      DataColumn(
                        label: Text('TREINARAM EM 30 DIAS'),
                        numeric: true,
                      ),
                      DataColumn(
                        label: Text('TREINOS EM 30 DIAS'),
                        numeric: true,
                      ),
                    ],
                    rows: [
                      for (final c in ins.courses)
                        DataRow(
                          cells: [
                            DataCell(
                              Text(
                                c.course,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(_num('${c.registered}')),
                            DataCell(_num('${c.subscribers}')),
                            DataCell(
                              _num(_pct(_ratio(c.subscribers, c.registered))),
                            ),
                            DataCell(_num('${c.active30d}')),
                            DataCell(_num('${c.checkins30d}')),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              _Section(
                title: 'Onde e como os alunos treinam',
                subtitle: 'Últimos 30 dias',
                child: _SideBySide(
                  children: [
                    _Panel(
                      title: 'Academias mais usadas',
                      child: ins.topGyms.isEmpty
                          ? const _Empty('Nenhum treino nos últimos 30 dias.')
                          : Column(
                              children: [
                                for (final (i, g) in ins.topGyms.indexed)
                                  _RankLine(
                                    position: i + 1,
                                    name: g.gymName,
                                    detail:
                                        '${g.students} ${g.students == 1 ? 'aluno' : 'alunos'}',
                                    value: '${g.checkins} treinos',
                                  ),
                              ],
                            ),
                    ),
                    _Panel(
                      title: 'Modalidades',
                      child: ins.modalities.isEmpty
                          ? const _Empty('Nenhum treino nos últimos 30 dias.')
                          : _BarList(
                              items: ins.modalities,
                              suffix: (_) => 'treinos',
                              highlightMax: true,
                              showShare: true,
                            ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              _Section(
                title: 'Onde os alunos mais treinam',
                child: o.topGyms.isEmpty
                    ? const _Empty('Nenhum check-in neste mês ainda.')
                    : Column(
                        children: [
                          for (final (i, g) in o.topGyms.indexed)
                            _RankLine(
                              position: i + 1,
                              name: g.gymName,
                              value: '${g.checkins} check-ins',
                            ),
                        ],
                      ),
              ),
            ],
            _Section(
              title: 'Investimento',
              subtitle: 'O que a faculdade paga ao UniHub neste mês',
              child: _SideBySide(
                children: [
                  Column(
                    children: [
                      _InvoiceLine(
                        'Taxa fixa do convênio',
                        o.invoice.monthlyFee,
                      ),
                      _InvoiceLine(
                        'Taxa por assinante (${o.subscribers} × ${formatBRL(university?.feePerStudent ?? 0)})',
                        o.invoice.perStudentFees,
                      ),
                      _InvoiceLine(
                        'Subsídio aos alunos (${o.subscribers} × ${formatBRL(university?.subsidyPerStudent ?? 0)})',
                        o.invoice.subsidies,
                      ),
                      const Divider(),
                      _InvoiceLine('Total', o.invoice.total, bold: true),
                    ],
                  ),
                  if (ins != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ins.costPerActiveStudent != null)
                          _InvoiceLine(
                            'Por aluno que treinou em 30 dias',
                            ins.costPerActiveStudent!,
                          ),
                        if (ins.costPerCheckin != null)
                          _InvoiceLine(
                            'Por treino realizado',
                            ins.costPerCheckin!,
                          ),
                        if (ins.planPrice > 0)
                          _InvoiceLine(
                            'Mensalidade do aluno com o subsídio',
                            ins.studentPrice,
                          ),
                        const SizedBox(height: UniHubSpacing.x3),
                        if (ins.planPrice > 0)
                          Text(
                            'Com o subsídio da faculdade, o aluno paga ${formatBRL(ins.studentPrice)} por mês em vez de ${formatBRL(ins.planPrice)} e treina em qualquer academia parceira, sem fidelidade.',
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: UniHubColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: UniHubSpacing.x8),
            const Text(
              'Os números são agregados. A faculdade vê só a frequência de cada aluno, nunca localização ou horários individuais.',
              style: TextStyle(
                fontSize: 12.5,
                color: UniHubColors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}

double _ratio(num part, num total) => total == 0 ? 0 : part / total;

String _pct(double ratio) => '${(ratio * 100).round()}%';

String _dec(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

Widget _num(String text) => Text(text, style: UniHubStyles.money(size: 14));

/// Rótulo do eixo Y; esconde o topo quando ele não cai num múltiplo da grade.
Widget _axisLabel(double value, TitleMeta meta) {
  if (value == meta.max && value % meta.appliedInterval != 0) {
    return const SizedBox.shrink();
  }
  return Text(
    value.toInt().toString(),
    style: const TextStyle(fontSize: 11, color: UniHubColors.textSecondary),
  );
}

const _monthNames = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

String _shortMonth(String referenceMonth) =>
    _monthNames[int.parse(referenceMonth.substring(5, 7)) - 1];

/// Bloco da página: divisória, título e conteúdo.
class _Section extends StatelessWidget {
  const _Section({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: UniHubSpacing.x10),
        const Divider(),
        const SizedBox(height: UniHubSpacing.x8),
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: const TextStyle(
              fontSize: 13,
              color: UniHubColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: UniHubSpacing.x6),
        child,
      ],
    );
  }
}

/// Lado a lado em telas largas, empilhado no celular.
class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = children.length;
        final wide = constraints.maxWidth >= (columns > 2 ? 980 : 760);
        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) const SizedBox(height: UniHubSpacing.x8),
                c,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const SizedBox(width: UniHubSpacing.x10),
              Expanded(child: c),
            ],
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    this.subtitle,
    this.legend = const [],
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<(Color, String)> legend;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: const TextStyle(
              fontSize: 12,
              color: UniHubColors.textSecondary,
            ),
          ),
        if (legend.isNotEmpty) ...[
          const SizedBox(height: UniHubSpacing.x2),
          Wrap(
            spacing: UniHubSpacing.x4,
            children: [
              for (final (color, label) in legend)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 3, color: color),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: UniHubColors.textSecondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
        const SizedBox(height: UniHubSpacing.x4),
        child,
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 14, color: UniHubColors.textSecondary),
  );
}

/// Lista de barras horizontais: rótulo, barra proporcional e valor.
class _BarList extends StatelessWidget {
  const _BarList({
    required this.items,
    required this.suffix,
    this.highlightMax = false,
    this.showShare = false,
  });

  final List<LabeledCount> items;
  final String Function(int count) suffix;
  final bool highlightMax;
  final bool showShare;

  @override
  Widget build(BuildContext context) {
    final maxCount = items.fold<int>(0, (m, e) => e.count > m ? e.count : m);
    final total = items.fold<int>(0, (s, e) => s + e.count);
    return Column(
      children: [
        for (final e in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      showShare && total > 0
                          ? '${e.count} ${suffix(e.count)} · ${_pct(e.count / total)}'
                          : '${e.count} ${suffix(e.count)}',
                      style: UniHubStyles.money(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: UniHubColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: maxCount == 0 ? 0 : e.count / maxCount,
                    minHeight: 6,
                    backgroundColor: UniHubColors.surface,
                    color: highlightMax && e.count == maxCount && maxCount > 0
                        ? UniHubColors.accent
                        : UniHubColors.border,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RankLine extends StatelessWidget {
  const _RankLine({
    required this.position,
    required this.name,
    required this.value,
    this.detail,
  });

  final int position;
  final String name;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: UniHubSpacing.x2),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$positionº',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: position == 1
                    ? UniHubColors.accent
                    : UniHubColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (detail != null) ...[
            Text(
              detail!,
              style: const TextStyle(
                fontSize: 12.5,
                color: UniHubColors.textSecondary,
              ),
            ),
            const SizedBox(width: UniHubSpacing.x4),
          ],
          Text(value, style: UniHubStyles.money(size: 14)),
        ],
      ),
    );
  }
}

/// Barras verticais simples (semanas, dias da semana).
class _CountBarChart extends StatelessWidget {
  const _CountBarChart({
    required this.labels,
    required this.values,
    required this.tooltip,
    this.highlightLast = false,
    this.labelEvery = 1,
  });

  final List<String> labels;
  final List<int> values;
  final String Function(int index) tooltip;

  /// Semana atual (incompleta) em laranja claro; as demais neutras, e o pico em laranja.
  final bool highlightLast;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    final maxCount = values.fold<int>(0, (m, v) => v > m ? v : m);
    final maxY = maxCount == 0 ? 4.0 : (maxCount * 1.15).ceilToDouble();
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY > 8 ? (maxY / 4).ceilToDouble() : 1,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: UniHubColors.divider, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: maxY > 8 ? (maxY / 4).ceilToDouble() : 1,
              getTitlesWidget: (value, meta) => _axisLabel(value, meta),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                if ((labels.length - 1 - i) % labelEvery != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    labels[i],
                    style: const TextStyle(
                      fontSize: 11,
                      color: UniHubColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => UniHubColors.textPrimary,
            getTooltipItem: (group, _, _, _) => BarTooltipItem(
              tooltip(group.x),
              const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
        barGroups: [
          for (final (i, v) in values.indexed)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: v.toDouble(),
                  width: values.length > 8 ? 14 : 24,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                  color: highlightLast && i == values.length - 1
                      ? UniHubColors.accentSoft
                      : (v == maxCount && maxCount > 0
                            ? UniHubColors.accent
                            : UniHubColors.border),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Assinantes (laranja) e alunos que treinaram (café) mês a mês.
class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.data});

  final List<({String month, int subscribers, int activeUsers, int checkins})>
  data;

  @override
  Widget build(BuildContext context) {
    final maxCount = data.fold<int>(
      0,
      (m, d) =>
          [m, d.subscribers, d.activeUsers].reduce((a, b) => a > b ? a : b),
    );
    final maxY = maxCount == 0 ? 4.0 : (maxCount * 1.15).ceilToDouble();
    LineChartBarData line(List<int> values, Color color) => LineChartBarData(
      spots: [
        for (final (i, v) in values.indexed) FlSpot(i.toDouble(), v.toDouble()),
      ],
      color: color,
      barWidth: 2.5,
      dotData: FlDotData(
        show: true,
        getDotPainter: (_, _, _, _) =>
            FlDotCirclePainter(radius: 3, color: color, strokeWidth: 0),
      ),
    );
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY > 8 ? (maxY / 4).ceilToDouble() : 1,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: UniHubColors.divider, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: maxY > 8 ? (maxY / 4).ceilToDouble() : 1,
              getTitlesWidget: (value, meta) => _axisLabel(value, meta),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i >= data.length || value != i.toDouble()) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _shortMonth(data[i].month),
                    style: const TextStyle(
                      fontSize: 11,
                      color: UniHubColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => UniHubColors.textPrimary,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  s.barIndex == 0
                      ? '${monthLabel(data[s.x.toInt()].month)}\n${s.y.toInt()} assinantes'
                      : '${s.y.toInt()} treinaram (${data[s.x.toInt()].checkins} treinos)',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
            ],
          ),
        ),
        lineBarsData: [
          line([for (final d in data) d.subscribers], UniHubColors.accent),
          line([for (final d in data) d.activeUsers], UniHubColors.textPrimary),
        ],
      ),
    );
  }
}

class _InvoiceLine extends StatelessWidget {
  const _InvoiceLine(this.label, this.value, {this.bold = false});

  final String label;
  final double value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: UniHubSpacing.x2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            formatBRL(value),
            style: UniHubStyles.money(
              size: 14,
              weight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Alunos da faculdade no programa, com o uso no mês.
class IesStudentsScreen extends ConsumerStatefulWidget {
  const IesStudentsScreen({super.key});

  @override
  ConsumerState<IesStudentsScreen> createState() => _IesStudentsScreenState();
}

class _IesStudentsScreenState extends ConsumerState<IesStudentsScreen> {
  String _search = '';
  String? _status;

  static const _statusLabels = {'active': 'Assinante', 'paused': 'Pausado'};

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(iesStudentsProvider);
    return studentsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          '$e',
          style: const TextStyle(color: UniHubColors.textSecondary),
        ),
      ),
      data: (students) {
        var rows = students;
        if (_search.isNotEmpty) {
          final q = _search.toLowerCase();
          rows = rows
              .where(
                (s) =>
                    s.name.toLowerCase().contains(q) ||
                    s.email.toLowerCase().contains(q),
              )
              .toList();
        }
        if (_status != null) {
          rows = rows
              .where(
                (s) =>
                    (_statusLabels[s.subscriptionStatus] ?? 'Sem plano') ==
                    _status,
              )
              .toList();
        }
        return ListView(
          padding: pagePadding(context),
          children: [
            PageTitle(
              'Alunos',
              subtitle: '${students.length} cadastrados no programa',
            ),
            const SizedBox(height: UniHubSpacing.x6),
            Wrap(
              spacing: UniHubSpacing.x3,
              runSpacing: UniHubSpacing.x3,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nome ou e-mail',
                      prefixIcon: Icon(LucideIcons.search, size: 18),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                FilterDropdown(
                  label: 'Situação',
                  value: _status,
                  options: const ['Assinante', 'Pausado', 'Sem plano'],
                  onChanged: (v) => setState(() => _status = v),
                ),
              ],
            ),
            const SizedBox(height: UniHubSpacing.x6),
            ResponsiveTable(
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('NOME')),
                  DataColumn(label: Text('E-MAIL')),
                  DataColumn(label: Text('SITUAÇÃO')),
                  DataColumn(label: Text('VISITAS NO MÊS'), numeric: true),
                  DataColumn(label: Text('ÚLTIMO TREINO')),
                ],
                rows: [
                  for (final s in rows)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            s.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(s.email)),
                        DataCell(
                          Text(
                            _statusLabels[s.subscriptionStatus] ?? 'Sem plano',
                          ),
                        ),
                        DataCell(
                          Text(
                            '${s.monthCheckins}',
                            style: UniHubStyles.money(size: 14),
                          ),
                        ),
                        DataCell(
                          Text(
                            s.lastCheckin == null
                                ? '—'
                                : formatDate(s.lastCheckin!),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: UniHubSpacing.x4),
            const Text(
              'A faculdade vê só frequência, nunca localização ou horários de cada aluno.',
              style: TextStyle(
                fontSize: 12.5,
                color: UniHubColors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}
