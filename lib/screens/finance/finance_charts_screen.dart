import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/finance_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Página Analítica Financeira
//
// Consolida dados de todas as telas do módulo Finanças em um só lugar
// (Dashboard, Dívidas, Planejar e Histórico) — ver
// doc/CHANGELOG_HELIX_ATUALIZADO.md, "Nova página Analítica do Dashboard":
// receitas, despesas, dívidas, planejamentos, metas, saldo atual, evolução
// mensal, gráficos por categoria, indicadores financeiros e percentuais de
// conclusão. Recebe os dados já carregados pela FinanceScreen, então
// atualiza automaticamente sempre que a tela é reaberta após qualquer
// alteração nos registros (criação, edição ou exclusão).
//
// Implementado com CustomPainter em vez de um pacote de gráficos externo,
// para não introduzir uma nova dependência de terceiros no projeto.
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF111820);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _gold = Color(0xFFFFBB33);
const _success = Color(0xFF22C55E);
const _danger = Color(0xFFEF4444);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

const List<Color> _categoryPalette = [
  Color(0xFF3B82F6),
  Color(0xFFFFBB33),
  Color(0xFF8B5CF6),
  Color(0xFF22C55E),
  Color(0xFFEF4444),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFF6366F1),
];

class FinanceChartsScreen extends StatelessWidget {
  final List<Debt> debts;
  final List<SavingsGoal> goals;
  final List<FinanceTransaction> transactions;
  final Map<String, double> summary;
  final double budgetLimit;
  final double monthlyGoal;
  final Map<String, double> houseSummary;

  const FinanceChartsScreen({
    super.key,
    required this.debts,
    required this.goals,
    required this.transactions,
    required this.summary,
    required this.budgetLimit,
    required this.monthlyGoal,
    this.houseSummary = const {},
  });

  @override
  Widget build(BuildContext context) {
    // Agrupa dívidas por categoria usando o valor restante (remaining) — é
    // o que efetivamente ainda está "em aberto" e faz sentido destacar no
    // gráfico.
    final byCategory = <String, double>{};
    for (final d in debts) {
      byCategory.update(d.category, (v) => v + d.remaining,
          ifAbsent: () => d.remaining);
    }
    byCategory.removeWhere((_, v) => v <= 0);
    final categories = byCategory.keys.toList()
      ..sort((a, b) => byCategory[b]!.compareTo(byCategory[a]!));

    final totalPendente = byCategory.values.fold<double>(0, (a, b) => a + b);
    final totalPago = debts.fold<double>(0, (sum, d) => sum + d.paidAmount);
    final totalGeral = totalPago + totalPendente;

    final quitadas = debts.where((d) => d.status == DebtStatus.quitada).length;
    final pendentes = debts.where((d) => d.status != DebtStatus.quitada).length;
    final atrasadas = debts.where((d) => d.isOverdue).length;

    final maiorDivida =
        debts.isEmpty ? 0.0 : debts.map((d) => d.remaining).reduce(max);
    final mediaDivida =
        debts.isEmpty ? 0.0 : totalPendente / (pendentes == 0 ? 1 : pendentes);
    final saudeFinanceira = totalGeral <= 0
        ? 1.0
        : (totalPago / totalGeral).clamp(0.0, 1.0).toDouble();

    final receitas = summary['receitas'] ?? 0;
    final despesas = summary['despesas'] ?? 0;
    final saldo = summary['saldo'] ?? 0;

    final monthlyEvolution = _monthlyEvolution(transactions);

    final hasAnyData =
        debts.isNotEmpty || goals.isNotEmpty || transactions.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        title: const Text('Analítica Financeira',
            style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: !hasAnyData
          ? const Center(
              child: Text(
                'Cadastre transações, metas ou dívidas para ver a\n'
                'análise completa aqui.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textMuted),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _sectionTitle('Visão geral do mês'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        icon: Icons.trending_up_rounded,
                        color: _success,
                        label: 'Receitas',
                        value: 'R\$ ${receitas.toStringAsFixed(2)}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statCard(
                        icon: Icons.trending_down_rounded,
                        color: _danger,
                        label: 'Despesas',
                        value: 'R\$ ${despesas.toStringAsFixed(2)}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statCard(
                        icon: Icons.account_balance_wallet_rounded,
                        color: saldo >= 0 ? _success : _danger,
                        label: 'Saldo',
                        value: 'R\$ ${saldo.toStringAsFixed(2)}',
                      ),
                    ),
                  ],
                ),
                if (monthlyEvolution.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Evolução mensal (saldo)'),
                  const SizedBox(height: 12),
                  _card(child: _MonthlyEvolutionChart(data: monthlyEvolution)),
                ],
                if (budgetLimit > 0) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Planejamento — orçamento do mês'),
                  const SizedBox(height: 12),
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Gasto x limite mensal',
                                style: TextStyle(
                                    color: _textMuted, fontSize: 12)),
                            Text(
                              '${((despesas / budgetLimit) * 100).clamp(0, 999).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                  color: _textPrimary,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (despesas / budgetLimit).clamp(0.0, 1.0).toDouble(),
                            minHeight: 10,
                            backgroundColor: _surface2,
                            valueColor: AlwaysStoppedAnimation(
                                despesas > budgetLimit ? _danger : _accent),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'R\$ ${despesas.toStringAsFixed(2)} de R\$ ${budgetLimit.toStringAsFixed(2)}',
                          style: const TextStyle(color: _textMuted, fontSize: 12),
                        ),
                        if (monthlyGoal > 0) ...[
                          const Divider(color: _surface2, height: 24),
                          _indicatorRow('Meta de economia do mês',
                              'R\$ ${monthlyGoal.toStringAsFixed(2)}'),
                          const SizedBox(height: 6),
                          _indicatorRow(
                            'Progresso da meta',
                            saldo >= monthlyGoal
                                ? 'Atingida ✅'
                                : '${((saldo / monthlyGoal) * 100).clamp(0, 100).toStringAsFixed(0)}%',
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if ((houseSummary['gastos'] ?? 0) > 0 ||
                    (houseSummary['receitas'] ?? 0) > 0) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Despesas de Casa'),
                  const SizedBox(height: 12),
                  _card(
                    child: Builder(builder: (context) {
                      final gastosCasa = houseSummary['gastos'] ?? 0;
                      final receitaCasa = houseSummary['receitas'] ?? 0;
                      // Evita divisão por zero quando não há receita da
                      // casa cadastrada (seção 4 da especificação).
                      final pct = receitaCasa <= 0
                          ? 0.0
                          : (gastosCasa / receitaCasa)
                              .clamp(0.0, 999.0)
                              .toDouble();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Gastos x receita da casa',
                                  style: TextStyle(
                                      color: _textMuted, fontSize: 12)),
                              Text(
                                '${(pct * 100).toStringAsFixed(0)}%',
                                style: const TextStyle(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: pct.clamp(0.0, 1.0).toDouble(),
                              minHeight: 10,
                              backgroundColor: _surface2,
                              valueColor: AlwaysStoppedAnimation(
                                  pct > 1 ? _danger : _accent),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'R\$ ${gastosCasa.toStringAsFixed(2)} de R\$ ${receitaCasa.toStringAsFixed(2)}',
                            style: const TextStyle(
                                color: _textMuted, fontSize: 12),
                          ),
                        ],
                      );
                    }),
                  ),
                ],
                if (goals.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Metas de poupança — % concluído'),
                  const SizedBox(height: 12),
                  _card(
                    child: Column(
                      children: [
                        for (final g in goals) ...[
                          _goalProgressRow(g),
                          if (g != goals.last)
                            const Divider(color: _surface2, height: 20),
                        ],
                      ],
                    ),
                  ),
                ],
                if (categories.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Distribuição das dívidas por categoria'),
                  const SizedBox(height: 12),
                  _card(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 200,
                          child: Row(
                            children: [
                              Expanded(
                                child: CustomPaint(
                                  painter: _DonutChartPainter(
                                    values: [
                                      for (final c in categories) byCategory[c]!
                                    ],
                                    colors: [
                                      for (var i = 0; i < categories.length; i++)
                                        _categoryPalette[
                                            i % _categoryPalette.length],
                                    ],
                                  ),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('Em aberto',
                                            style: TextStyle(
                                                color: _textMuted, fontSize: 11)),
                                        const SizedBox(height: 4),
                                        FittedBox(
                                          child: Text(
                                            'R\$ ${totalPendente.toStringAsFixed(0)}',
                                            style: const TextStyle(
                                                color: _textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        ...List.generate(categories.length, (i) {
                          final cat = categories[i];
                          final value = byCategory[cat]!;
                          final pct =
                              totalPendente <= 0 ? 0.0 : value / totalPendente;
                          return _legendRow(
                            color: _categoryPalette[i % _categoryPalette.length],
                            label: cat,
                            value: value,
                            pct: pct,
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle('Quitado x Pendente'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          icon: Icons.check_circle_rounded,
                          color: _success,
                          label: 'Total quitado',
                          value: 'R\$ ${totalPago.toStringAsFixed(2)}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          icon: Icons.pending_actions_rounded,
                          color: _gold,
                          label: 'Total pendente',
                          value: 'R\$ ${totalPendente.toStringAsFixed(2)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Progresso geral de pagamento',
                                style: TextStyle(
                                    color: _textMuted, fontSize: 12)),
                            Text('${(saudeFinanceira * 100).toStringAsFixed(0)}%',
                                style: const TextStyle(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: saudeFinanceira,
                            minHeight: 10,
                            backgroundColor: _surface2,
                            valueColor: AlwaysStoppedAnimation(
                                saudeFinanceira >= 0.7 ? _success : _gold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle('Quantidade de dívidas'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          icon: Icons.list_alt_rounded,
                          color: _accent,
                          label: 'Total',
                          value: '${debts.length}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          icon: Icons.check_rounded,
                          color: _success,
                          label: 'Quitadas',
                          value: '$quitadas',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          icon: Icons.warning_amber_rounded,
                          color: _danger,
                          label: 'Atrasadas',
                          value: '$atrasadas',
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                _sectionTitle('Indicadores financeiros'),
                const SizedBox(height: 12),
                _card(
                  child: Column(
                    children: [
                      _indicatorRow('Maior dívida em aberto',
                          'R\$ ${maiorDivida.toStringAsFixed(2)}'),
                      const Divider(color: _surface2, height: 20),
                      _indicatorRow('Dívida média em aberto',
                          'R\$ ${mediaDivida.toStringAsFixed(2)}'),
                      const Divider(color: _surface2, height: 20),
                      _indicatorRow('Saldo do mês (Finanças)',
                          'R\$ ${saldo.toStringAsFixed(2)}'),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  /// Agrupa transações por mês (últimos 6 meses, incluindo o atual) e
  /// calcula o saldo líquido (receitas − despesas) de cada um, para o
  /// gráfico de evolução mensal.
  List<_MonthPoint> _monthlyEvolution(List<FinanceTransaction> txs) {
    if (txs.isEmpty) return [];
    final now = DateTime.now();
    final months = List.generate(6, (i) {
      final m = DateTime(now.year, now.month - (5 - i), 1);
      return m;
    });

    return months.map((m) {
      final inMonth = txs.where(
          (t) => t.date.year == m.year && t.date.month == m.month);
      final receitas = inMonth
          .where((t) => t.type == TransactionType.receita)
          .fold<double>(0, (a, t) => a + t.amount);
      final despesas = inMonth
          .where((t) => t.type == TransactionType.despesa)
          .fold<double>(0, (a, t) => a + t.amount);
      return _MonthPoint(month: m, saldo: receitas - despesas);
    }).toList();
  }

  Widget _goalProgressRow(SavingsGoal g) {
    final pct = (g.progress * 100).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('${g.emoji} ${g.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              Text('$pct%',
                  style: const TextStyle(
                      color: _accent, fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: g.progress,
              minHeight: 8,
              backgroundColor: _surface2,
              valueColor: const AlwaysStoppedAnimation(_accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(text,
      style: const TextStyle(
          color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 15));

  Widget _card({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: child,
      );

  Widget _statCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                maxLines: 1,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _textMuted, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _legendRow({
    required Color color,
    required String label,
    required double value,
    required double pct,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _textPrimary, fontSize: 13)),
          ),
          Text('${(pct * 100).toStringAsFixed(0)}%',
              style: const TextStyle(color: _textMuted, fontSize: 12)),
          const SizedBox(width: 8),
          SizedBox(
            width: 78,
            child: Text(
              'R\$ ${value.toStringAsFixed(2)}',
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _indicatorRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(label,
              style: const TextStyle(color: _textMuted, fontSize: 13)),
        ),
        Text(value,
            style: const TextStyle(
                color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }
}

class _MonthPoint {
  final DateTime month;
  final double saldo;
  _MonthPoint({required this.month, required this.saldo});
}

const _monthAbbrev = [
  '', 'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
  'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
];

/// Mini gráfico de barras (uma por mês) mostrando o saldo líquido — sem
/// depender de nenhum pacote externo.
class _MonthlyEvolutionChart extends StatelessWidget {
  final List<_MonthPoint> data;
  const _MonthlyEvolutionChart({required this.data});

  @override
  Widget build(BuildContext context) {
    final maxAbs = data
        .map((p) => p.saldo.abs())
        .fold<double>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      p.saldo == 0
                          ? '0'
                          : (p.saldo / 1000).abs() >= 1
                              ? '${(p.saldo / 1000).toStringAsFixed(1)}k'
                              : p.saldo.toStringAsFixed(0),
                      style: TextStyle(
                          color: p.saldo >= 0 ? _success : _danger,
                          fontSize: 9,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 6 +
                          (p.saldo.abs() / maxAbs * 80)
                              .clamp(0.0, 80.0)
                              .toDouble(),
                      decoration: BoxDecoration(
                        color: p.saldo >= 0 ? _success : _danger,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_monthAbbrev[p.month.month],
                        style: const TextStyle(color: _textMuted, fontSize: 10)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}


/// Desenha um gráfico de rosca simples a partir de uma lista de valores,
/// sem depender de nenhum pacote externo.
class _DonutChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _DonutChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const strokeWidth = 22.0;

    var startAngle = -pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * 2 * pi;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep - 0.02, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.colors != colors;
}
