import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import '../../services/finance_storage_service.dart';
import 'finance_categories_screen.dart';
import 'finance_charts_screen.dart';
import 'finance_debt_form_sheet.dart';
import 'finance_goal_sheet.dart';
import 'finance_history_pdf.dart';
import 'finance_house_expense_sheet.dart';
import 'finance_transaction_sheet.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Tela Financeira (v2, pós-auditoria)
//
// Mudanças em relação à v1 (conforme Auditoria_Projeto_Helix.md):
//   • Ordem das abas: Dashboard, Dívidas, Planejar, Histórico
//   • Aba "Conquistas" removida (conquistas agora aparecem inline no Dashboard)
//   • "Histórico" ocupa a posição antes ocupada por "Conquistas"
//   • Botão "+ Registrar" (transação) foi substituído por "+ Dívida" na aba
//     Dívidas, abrindo diretamente o formulário de cadastro
//   • Histórico permite editar qualquer dívida cadastrada; ao salvar, o
//     Dashboard, a aba Dívidas, os indicadores e as conquistas/XP do módulo
//     são recalculados automaticamente
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF111820);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _gold = Color(0xFFFFBB33);
const _success = Color(0xFF22C55E);
const _danger = Color(0xFFEF4444);
const _warning = Color(0xFFF59E0B);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

/// Cor associada a cada [TransactionStatus] — reutilizada pelos cards de
/// Histórico e Dashboard para exibir o badge de status.
Color transactionStatusColor(TransactionStatus s) {
  switch (s) {
    case TransactionStatus.recebido:
    case TransactionStatus.pago:
      return _success;
    case TransactionStatus.pendente:
      return _warning;
    case TransactionStatus.atrasado:
      return _danger;
    case TransactionStatus.cancelado:
      return _textMuted;
  }
}

/// Cor associada a cada [PlanningStatus] — usada pelo card de meta no
/// Histórico.
Color planningStatusColor(PlanningStatus s) {
  switch (s) {
    case PlanningStatus.planejado:
      return _accent;
    case PlanningStatus.emAndamento:
      return _warning;
    case PlanningStatus.concluido:
      return _success;
    case PlanningStatus.cancelado:
      return _textMuted;
  }
}

/// Pequeno badge de texto usado para exibir o Status de um registro nos
/// cards de Histórico — ver melhoria "Padronização do campo Status".
Widget statusBadge(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );

class FinanceScreen extends StatefulWidget {
  /// Repassa XP ganho no módulo financeiro para o StorageService principal
  /// (mesmo padrão descrito em doc/INTEGRACAO_FINANCE.md).
  final ValueChanged<int>? onFinanceXpEarned;

  const FinanceScreen({super.key, this.onFinanceXpEarned});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool _loading = true;
  Map<String, double> _summary = {};
  List<Debt> _debts = [];
  List<SavingsGoal> _goals = [];
  List<FinanceTransaction> _transactions = [];
  List<FinanceAchievement> _achievements = [];
  double _budgetLimit = 0;
  double _monthlyGoal = 0;
  List<MonthlyBudget> _monthlyBudgets = [];
  List<HouseExpense> _houseExpenses = [];
  Map<String, double> _houseSummary = {};

  @override
  void initState() {
    super.initState();
    // 5 abas, nesta ordem: Dashboard, Dívidas, Planejar, Desp. Casa,
    // Histórico.
    _tabController = TabController(length: 5, vsync: this);
    // Reconstrói a tela ao trocar de aba (o FAB muda de ação por aba —
    // "+ Dívida", "+ Meta", "+ Despesa" — e não aparece em Histórico).
    _tabController.addListener(() => setState(() {}));
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool _loadError = false;

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final summary = await FinanceStorageService.loadMonthlySummary();
      final debts = await FinanceStorageService.loadDebts();
      final goals = await FinanceStorageService.loadGoals();
      final transactions = await FinanceStorageService.loadTransactions();
      final achievements = await FinanceStorageService.loadAchievements();
      // Ver melhoria "Planejamento por Referência Mensal": cada
      // competência (mês/ano) tem seu próprio orçamento. O Dashboard e os
      // Gráficos continuam mostrando apenas o orçamento do **mês atual**
      // (ver `findMonthlyBudget`); a aba Planejar mostra a lista completa.
      final monthlyBudgets = await FinanceStorageService.loadMonthlyBudgets();
      final now = DateTime.now();
      final currentBudget = FinanceStorageService.findMonthlyBudget(
          monthlyBudgets, now.year, now.month);
      final houseExpenses = await FinanceStorageService.loadHouseExpenses();
      final houseSummary = await FinanceStorageService.loadHouseSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _debts = debts;
        _goals = goals;
        _transactions = transactions;
        _achievements = achievements;
        _budgetLimit = currentBudget?.budgetLimit ?? 0;
        _monthlyGoal = currentBudget?.monthlyGoal ?? 0;
        _monthlyBudgets = monthlyBudgets;
        _houseExpenses = houseExpenses;
        _houseSummary = houseSummary;
        _loading = false;
      });
    } catch (e) {
      // Nunca deixa a tela presa em loading infinito — se algo inesperado
      // falhar (ex.: dado legado incompatível que escapou do parser
      // defensivo), mostra uma tela de erro com opção de corrigir.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  /// Apaga todos os dados do módulo financeiro (transações, dívidas, metas,
  /// hábitos, missões, streak, conquistas e XP) e recarrega do zero.
  /// Ação de recuperação para quando dados de uma versão anterior do app
  /// (mesmo dispositivo/mesmas chaves) impedem o carregamento normal.
  Future<void> _confirmAndClearData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Corrigir dados financeiros?',
            style: TextStyle(color: _textPrimary)),
        content: const Text(
          'Isso apaga permanentemente todas as transações, dívidas, metas, '
          'hábitos e conquistas do módulo Finanças (o restante do HELIX não '
          'é afetado). Use apenas se a tela não estiver carregando.',
          style: TextStyle(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar',
                style: TextStyle(color: _textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apagar e corrigir',
                style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await FinanceStorageService.clearAll();
    await _loadAll();
  }

  /// Abre o formulário de dívida (criação se [debt] for nulo, edição caso
  /// contrário) e, ao salvar, atualiza automaticamente todo o módulo:
  /// Dashboard, aba Dívidas, gráficos/indicadores e conquistas/XP.
  Future<void> _openDebtForm({Debt? debt}) async {
    final result = await showFinanceDebtFormSheet(context, debt: debt);
    if (result == null) return;

    final unlocked = await FinanceStorageService.updateDebt(result);
    await _loadAll(); // recalcula Dashboard, Dívidas, indicadores

    if (!mounted) return;

    if (unlocked.isNotEmpty) {
      final totalXp = unlocked.fold<int>(0, (sum, a) => sum + a.xpReward);
      widget.onFinanceXpEarned?.call(totalXp);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _surface2,
          content: Text(
            '🏆 Conquista desbloqueada: ${unlocked.map((a) => a.title).join(", ")} '
            '(+$totalXp XP)',
            style: const TextStyle(color: _gold),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _surface2,
          content: Text(
            debt == null ? 'Dívida cadastrada.' : 'Dívida atualizada.',
            style: const TextStyle(color: _textPrimary),
          ),
        ),
      );
    }
  }

  /// Repassa XP ao StorageService principal e mostra um snackbar de
  /// feedback, seguindo o mesmo padrão de _openDebtForm().
  void _grantXp(int amount, String reason) {
    widget.onFinanceXpEarned?.call(amount);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _surface2,
        content: Text('$reason (+$amount XP)',
            style: const TextStyle(color: _gold)),
      ),
    );
  }

  /// Marca um hábito financeiro como concluído hoje (se ainda não estava) e
  /// atualiza o streak financeiro — incrementa a cada dia que o usuário
  /// completa pelo menos um hábito (ver doc/INTEGRACAO_FINANCE.md,
  /// "Streak financeiro").
  Future<void> _markHabitCompleted(String habitId) async {
    final habits = await FinanceStorageService.loadHabits();
    final index = habits.indexWhere((h) => h.id == habitId);
    if (index == -1 || habits[index].completedToday) return;

    habits[index] = FinanceHabit(
      id: habits[index].id,
      title: habits[index].title,
      description: habits[index].description,
      emoji: habits[index].emoji,
      xpReward: habits[index].xpReward,
      completedToday: true,
    );
    await FinanceStorageService.saveHabits(habits);

    final today = DateTime.now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    final lastDay = await FinanceStorageService.loadFinanceLastDay();
    if (lastDay != todayKey) {
      final currentStreak = await FinanceStorageService.loadFinanceStreak();
      await FinanceStorageService.saveFinanceStreak(
          currentStreak + 1, todayKey);
    }
  }

  /// Abre o formulário de nova transação e, ao salvar, concede XP e
  /// atualiza hábitos/streak/dashboard.
  Future<void> _registerTransaction() async {
    final tx = await showFinanceTransactionSheet(context);
    if (tx == null) return;

    await FinanceStorageService.saveTransaction(tx);
    await _markHabitCompleted('habit_registro');
    await FinanceStorageService.addXpEvent(FinanceXpEvent(
      reason: 'Transação registrada',
      amount: kTransactionXpReward,
      date: DateTime.now(),
    ));
    await _loadAll();
    if (!mounted) return;
    _grantXp(kTransactionXpReward, 'Transação registrada');
  }

  /// Edita uma transação já existente (acessado pelo Histórico). Não
  /// concede XP — apenas correção de um registro já contabilizado (ver
  /// doc/CHANGELOG_HELIX_ATUALIZADO.md, "Integração Dashboard → Histórico").
  Future<void> _editTransaction(FinanceTransaction tx) async {
    final updated = await showFinanceTransactionSheet(context, transaction: tx);
    if (updated == null) return;

    await FinanceStorageService.updateTransaction(updated);
    await _loadAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _surface2,
        content: Text('Transação atualizada.',
            style: TextStyle(color: _textPrimary)),
      ),
    );
  }

  /// Abre o formulário de nova meta de poupança.
  Future<void> _createGoal() async {
    final goal = await showFinanceGoalSheet(context);
    if (goal == null) return;

    await FinanceStorageService.updateGoal(goal);
    await _loadAll();
  }

  /// Edita uma meta já existente (acessado pelo Planejar ou pelo
  /// Histórico) — ver doc/CHANGELOG_HELIX_ATUALIZADO.md, "Integração
  /// Planejar → Histórico".
  Future<void> _editGoal(SavingsGoal goal) async {
    final updated = await showFinanceGoalSheet(context, goal: goal);
    if (updated == null) return;

    await FinanceStorageService.updateGoal(updated);
    await _loadAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _surface2,
        content:
            Text('Meta atualizada.', style: TextStyle(color: _textPrimary)),
      ),
    );
  }

  /// Edita o orçamento mensal (limite de gastos e meta de economia) de uma
  /// referência (mês/ano) específica — ver melhoria "Planejamento por
  /// Referência Mensal". Passe [initialReference] para abrir o diálogo já
  /// em uma competência específica (ex.: ao tocar num item do histórico de
  /// orçamentos); por padrão abre no mês/ano atual.
  Future<void> _editBudget({DateTime? initialReference}) async {
    var reference = DateTime(
      (initialReference ?? DateTime.now()).year,
      (initialReference ?? DateTime.now()).month,
    );
    MonthlyBudget? existing = FinanceStorageService.findMonthlyBudget(
        _monthlyBudgets, reference.year, reference.month);
    final limitCtrl = TextEditingController(
        text: (existing?.budgetLimit ?? 0).toStringAsFixed(2));
    final goalCtrl = TextEditingController(
        text: (existing?.monthlyGoal ?? 0).toStringAsFixed(2));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> pickReference() async {
            // Seletor de Mês/Ano apenas — ver especificação "Novo campo:
            // Referência" (não é necessário selecionar o dia).
            final picked = await showDialog<DateTime>(
              context: ctx,
              builder: (_) => _MonthYearPickerDialog(initial: reference),
            );
            if (picked == null) return;
            reference = DateTime(picked.year, picked.month);
            // "O planejamento deverá ser carregado automaticamente quando
            // o usuário selecionar a referência correspondente" — busca o
            // orçamento já salvo para a nova referência (se houver) e
            // preenche os campos automaticamente.
            existing = FinanceStorageService.findMonthlyBudget(
                _monthlyBudgets, reference.year, reference.month);
            limitCtrl.text = (existing?.budgetLimit ?? 0).toStringAsFixed(2);
            goalCtrl.text = (existing?.monthlyGoal ?? 0).toStringAsFixed(2);
            setDialogState(() {});
          }

          return AlertDialog(
            backgroundColor: _surface,
            title: const Text('Orçamento Mensal',
                style: TextStyle(color: _textPrimary)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: pickReference,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: _surface2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_month_rounded,
                            color: _textMuted, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Referência: ${kMonthNamesPt[reference.month - 1]}/${reference.year}',
                            style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (existing != null)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.info_outline_rounded,
                                color: _accent, size: 16),
                          ),
                        const Icon(Icons.expand_more_rounded,
                            color: _textMuted),
                      ],
                    ),
                  ),
                ),
                if (existing != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Já existe um orçamento para este mês — os valores '
                      'abaixo serão substituídos ao salvar.',
                      style: TextStyle(color: _accent, fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: limitCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _textPrimary),
                  decoration: const InputDecoration(
                      labelText: 'Limite de gastos (R\$)',
                      labelStyle: TextStyle(color: _textMuted)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: goalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _textPrimary),
                  decoration: const InputDecoration(
                      labelText: 'Meta de economia (R\$)',
                      labelStyle: TextStyle(color: _textMuted)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar',
                    style: TextStyle(color: _textMuted)),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Salvar', style: TextStyle(color: _accent)),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true) return;

    final limit = double.tryParse(limitCtrl.text.replaceAll(',', '.')) ?? 0;
    final goal = double.tryParse(goalCtrl.text.replaceAll(',', '.')) ?? 0;
    await FinanceStorageService.saveMonthlyBudget(MonthlyBudget(
      year: reference.year,
      month: reference.month,
      budgetLimit: limit,
      monthlyGoal: goal,
    ));
    await _loadAll();
  }

  /// Abre a tela de aporte direto em uma meta existente e, ao confirmar,
  /// concede XP e atualiza hábitos/streak/dashboard.
  Future<void> _contributeToGoal(SavingsGoal goal) async {
    final updated =
        await showFinanceGoalContributionSheet(context, goal: goal);
    if (updated == null) return;

    await FinanceStorageService.updateGoal(updated);
    await _markHabitCompleted('habit_meta');
    await FinanceStorageService.addXpEvent(FinanceXpEvent(
      reason: 'Aporte em meta de poupança',
      amount: kGoalContributionXpReward,
      date: DateTime.now(),
    ));
    await _loadAll();
    if (!mounted) return;
    _grantXp(kGoalContributionXpReward, 'Aporte em ${updated.name}');
  }

  /// Diálogo de confirmação genérico, reutilizado por todas as exclusões
  /// de registros (ver especificação "Exclusão de Registros").
  Future<bool> _confirmDeletion(String title, String message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: Text(title, style: const TextStyle(color: _textPrimary)),
        content: Text(message, style: const TextStyle(color: _textMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: _textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Exclui uma transação — atualiza Dashboard, Histórico, gráficos e
  /// indicadores imediatamente (não desfaz XP já concedido).
  Future<void> _deleteTransaction(FinanceTransaction tx) async {
    final ok = await _confirmDeletion(
      'Excluir registro?',
      '"${tx.description?.isNotEmpty == true ? tx.description : tx.category}" '
      '(R\$ ${tx.amount.toStringAsFixed(2)}) será removido permanentemente.',
    );
    if (!ok) return;
    await FinanceStorageService.deleteTransaction(tx.id);
    await _loadAll();
  }

  /// Exclui uma dívida.
  Future<void> _deleteDebt(Debt debt) async {
    final ok = await _confirmDeletion(
      'Excluir dívida?',
      '"${debt.institution}" será removida permanentemente.',
    );
    if (!ok) return;
    await FinanceStorageService.deleteDebt(debt.id);
    await _loadAll();
  }

  /// Exclui uma meta de poupança.
  Future<void> _deleteGoal(SavingsGoal goal) async {
    final ok = await _confirmDeletion(
      'Excluir meta?',
      '"${goal.name}" será removida permanentemente.',
    );
    if (!ok) return;
    await FinanceStorageService.deleteGoal(goal.id);
    await _loadAll();
  }

  /// Abre o formulário de despesa da casa (criação se [expense] for nulo,
  /// edição caso contrário) — acessível pelo botão "+ Registrar Despesa"
  /// da aba Desp. Casa e pelo toque em qualquer item no Histórico.
  Future<void> _openHouseExpenseForm({HouseExpense? expense}) async {
    final result =
        await showFinanceHouseExpenseSheet(context, expense: expense);
    if (result == null) return;

    await FinanceStorageService.updateHouseExpense(result);
    await _loadAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _surface2,
        content: Text(
          expense == null ? 'Despesa registrada.' : 'Despesa atualizada.',
          style: const TextStyle(color: _textPrimary),
        ),
      ),
    );
  }

  /// Exclui um registro de despesa da casa — atualiza imediatamente os
  /// cards da aba, a Analítica e o Histórico (seção "Regras de Negócio").
  Future<void> _deleteHouseExpense(HouseExpense expense) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Excluir despesa?',
            style: TextStyle(color: _textPrimary)),
        content: Text(
          '"${expense.description}" (R\$ ${expense.amount.toStringAsFixed(2)}) '
          'será removida permanentemente.',
          style: const TextStyle(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: _textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await FinanceStorageService.deleteHouseExpense(expense.id);
    await _loadAll();
  }

  /// Exporta o relatório PDF do Histórico com exatamente os registros
  /// exibidos após os filtros aplicados — ver melhoria "Exportação de PDF
  /// pelo Histórico" (a exportação deixou de existir apenas na aba Desp.
  /// Casa e passou a refletir a consulta atual do Histórico).
  Future<void> _exportHistoryReport({
    required List<HistoryPdfEntry> entries,
    required String periodLabel,
    required Map<String, String> filterLabels,
  }) async {
    try {
      await exportHistoryPdf(
        entries: entries,
        periodLabel: periodLabel,
        filterLabels: filterLabels,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: _surface2,
          content: Text('Não foi possível gerar o PDF.',
              style: TextStyle(color: _danger)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HELIX',
                style: TextStyle(
                    color: _gold, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            Text('Finanças',
                style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: _accent,
          labelColor: _accent,
          unselectedLabelColor: _textMuted,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Dashboard'),
            Tab(text: 'Dívidas'),
            Tab(text: 'Planejar'),
            Tab(text: 'Desp. Casa'),
            Tab(text: 'Histórico'),
          ],
        ),
        actions: [
          // "Configurações" — ver especificação "Gerenciamento de
          // Categorias": a opção de corrigir/apagar dados continua
          // existindo aqui dentro, junto com o novo item "Categorias".
          PopupMenuButton<String>(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined, color: _textMuted),
            color: _surface,
            onSelected: (value) {
              if (value == 'categorias') {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const FinanceCategoriesScreen(),
                ));
              } else if (value == 'corrigir') {
                _confirmAndClearData();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'categorias',
                child: Row(
                  children: [
                    Icon(Icons.sell_outlined, color: _textMuted, size: 18),
                    SizedBox(width: 10),
                    Text('Categorias', style: TextStyle(color: _textPrimary)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'corrigir',
                child: Row(
                  children: [
                    Icon(Icons.build_circle_outlined,
                        color: _textMuted, size: 18),
                    SizedBox(width: 10),
                    Text('Corrigir dados financeiros',
                        style: TextStyle(color: _textPrimary)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _accent))
          : _loadError
              ? _errorState()
              : TabBarView(
              controller: _tabController,
              children: [
                _DashboardTab(
                  summary: _summary,
                  debts: _debts,
                  goals: _goals,
                  transactions: _transactions,
                  achievements: _achievements,
                  budgetLimit: _budgetLimit,
                  monthlyGoal: _monthlyGoal,
                  houseSummary: _houseSummary,
                  onEditTransaction: _editTransaction,
                ),
                _DebtsTab(
                  debts: _debts,
                  onAddDebt: () => _openDebtForm(),
                  onEditDebt: (d) => _openDebtForm(debt: d),
                  onDeleteDebt: _deleteDebt,
                ),
                _PlanTab(
                  goals: _goals,
                  budgetLimit: _budgetLimit,
                  monthlyGoal: _monthlyGoal,
                  monthlyBudgets: _monthlyBudgets,
                  onReload: _loadAll,
                  onContributeGoal: _contributeToGoal,
                  onEditGoal: _editGoal,
                  onAddGoal: _createGoal,
                  onEditBudget: _editBudget,
                  onDeleteGoal: _deleteGoal,
                ),
                _HouseExpensesTab(
                  summary: _houseSummary,
                  expenses: _houseExpenses,
                  onAddExpense: () => _openHouseExpenseForm(),
                  onEditExpense: (e) => _openHouseExpenseForm(expense: e),
                  onDeleteExpense: _deleteHouseExpense,
                ),
                _HistoryTab(
                  debts: _debts,
                  transactions: _transactions,
                  goals: _goals,
                  houseExpenses: _houseExpenses,
                  onDeleteDebt: _deleteDebt,
                  onDeleteTransaction: _deleteTransaction,
                  onDeleteGoal: _deleteGoal,
                  onDeleteHouseExpense: _deleteHouseExpense,
                  onExportReport: _exportHistoryReport,
                ),
              ],
            ),
      floatingActionButton: _buildFab(),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: _danger, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Não foi possível carregar os dados financeiros.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Isso costuma acontecer quando há dados de uma versão anterior '
              'do app salvos no aparelho. Tente novamente ou corrija os dados.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textMuted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _loadAll,
                  child: const Text('Tentar novamente'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _confirmAndClearData,
                  style: ElevatedButton.styleFrom(backgroundColor: _danger),
                  child: const Text('Corrigir dados',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// FAB muda de ação conforme a aba ativa:
  /// Dashboard → "+ Registrar" (transação), Dívidas → "+ Dívida",
  /// Planejar → "+ Meta", Desp. Casa → "+ Despesa", Histórico → nenhum
  /// (cadastro fica restrito às abas de origem; no Histórico, a edição é
  /// feita tocando diretamente no item da lista).
  Widget? _buildFab() {
    if (_loadError) return null;
    switch (_tabController.index) {
      case 0:
        return FloatingActionButton.extended(
          onPressed: _registerTransaction,
          backgroundColor: _accent,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label:
              const Text('Registrar', style: TextStyle(color: Colors.white)),
        );
      case 1:
        return FloatingActionButton.extended(
          onPressed: () => _openDebtForm(),
          backgroundColor: _accent,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          // Botão renomeado de "+ Registrar" para "+ Dívida", abrindo
          // diretamente o formulário de cadastro (sem passos intermediários).
          label: const Text('Dívida', style: TextStyle(color: Colors.white)),
        );
      case 2:
        return FloatingActionButton.extended(
          onPressed: _createGoal,
          backgroundColor: _accent,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text('Meta', style: TextStyle(color: Colors.white)),
        );
      case 3:
        // Desp. Casa — ver especificação "Módulo Financeiro – Nova Aba
        // 'Desp. Casa'", seção 2 ("+ Registrar Despesa").
        return FloatingActionButton.extended(
          onPressed: () => _openHouseExpenseForm(),
          backgroundColor: _accent,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text('Despesa', style: TextStyle(color: Colors.white)),
        );
      case 4:
        // Histórico: sem FAB — cadastro de novos registros acontece nas
        // abas de origem; aqui só é possível editar itens já existentes.
        return null;
      default:
        return null;
    }
  }
}

// ── Dashboard ─────────────────────────────────────────────────────────────

class _DashboardTab extends StatelessWidget {
  final Map<String, double> summary;
  final List<Debt> debts;
  final List<SavingsGoal> goals;
  final List<FinanceTransaction> transactions;
  final List<FinanceAchievement> achievements;
  final double budgetLimit;
  final double monthlyGoal;
  final Map<String, double> houseSummary;
  final Future<void> Function(FinanceTransaction) onEditTransaction;

  const _DashboardTab({
    required this.summary,
    required this.debts,
    required this.goals,
    required this.transactions,
    required this.achievements,
    required this.budgetLimit,
    required this.monthlyGoal,
    required this.onEditTransaction,
    this.houseSummary = const {},
  });

  /// Ids de transações "sintéticas", geradas automaticamente pela
  /// sincronização com dívidas/despesas da casa (ver
  /// FinanceStorageService._debtPaymentTransactionId/
  /// _houseExpenseTransactionId). Ficam de fora da edição rápida do
  /// Dashboard — a edição desses registros continua acontecendo apenas na
  /// aba de origem (Dívidas / Desp. Casa), mesmo padrão já usado no
  /// Histórico.
  static bool _isSyntheticTransaction(String id) =>
      id.startsWith('debt_payment_') || id.startsWith('house_expense_');

  /// Abre uma lista das transações editáveis do mês (do tipo selecionado)
  /// — toque em qualquer item reabre o mesmo formulário já usado para
  /// cadastrar ("+ Registrar"), com os valores atuais carregados
  /// automaticamente. Ao salvar, todo o módulo é recalculado (Dashboard,
  /// indicadores e demais telas) — ver melhoria "Dashboard Financeiro —
  /// Edição dos Dados Cadastrados".
  void _openEditableList(
    BuildContext context, {
    required String title,
    required TransactionType type,
  }) {
    final now = DateTime.now();
    final items = transactions
        .where((t) =>
            t.type == type &&
            t.date.year == now.year &&
            t.date.month == now.month &&
            !_isSyntheticTransaction(t.id))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ),
                    const Icon(Icons.edit_rounded,
                        color: _textMuted, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Toque em um registro para editá-lo.',
                  style: TextStyle(
                      color: _textMuted.withValues(alpha: 0.9), fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'Nenhum registro este mês.',
                          style: const TextStyle(
                              color: _textMuted, fontSize: 13),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, i) =>
                            _TransactionHistoryCard(
                          transaction: items[i],
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onEditTransaction(items[i]);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saldo = summary['saldo'] ?? 0;
    final receitas = summary['receitas'] ?? 0;
    final despesas = summary['despesas'] ?? 0;
    final totalDevido =
        debts.fold<double>(0, (sum, d) => sum + d.remaining);
    final unlockedAchievements =
        achievements.where((a) => a.unlocked).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Saldo do mês',
                  style: TextStyle(color: _textMuted, fontSize: 13)),
              const SizedBox(height: 6),
              Text(
                'R\$ ${saldo.toStringAsFixed(2)}',
                style: TextStyle(
                  color: saldo >= 0 ? _success : _danger,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openEditableList(
                  context,
                  title: 'Editar Receitas',
                  type: TransactionType.receita,
                ),
                child: _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Receitas',
                                style: TextStyle(
                                    color: _textMuted, fontSize: 12)),
                          ),
                          Icon(Icons.edit_rounded,
                              color: _textMuted.withValues(alpha: 0.6),
                              size: 14),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('R\$ ${receitas.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: _success,
                              fontWeight: FontWeight.bold,
                              fontSize: 18)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openEditableList(
                  context,
                  title: 'Editar Despesas',
                  type: TransactionType.despesa,
                ),
                child: _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Despesas',
                                style: TextStyle(
                                    color: _textMuted, fontSize: 12)),
                          ),
                          Icon(Icons.edit_rounded,
                              color: _textMuted.withValues(alpha: 0.6),
                              size: 14),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('R\$ ${despesas.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: _danger,
                              fontWeight: FontWeight.bold,
                              fontSize: 18)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_rounded,
                    color: _gold, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Total em dívidas em aberto',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'R\$ ${totalDevido.toStringAsFixed(2)}',
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                            color: _gold,
                            fontWeight: FontWeight.bold,
                            fontSize: 20),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _surface2,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${debts.where((d) => d.status != DebtStatus.quitada && d.status != DebtStatus.cancelada).length}',
                  style: const TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => FinanceChartsScreen(
              debts: debts,
              goals: goals,
              transactions: transactions,
              summary: summary,
              budgetLimit: budgetLimit,
              monthlyGoal: monthlyGoal,
              houseSummary: houseSummary,
            ),
          )),
          child: _card(
            child: Row(
              children: [
                const Icon(Icons.pie_chart_rounded, color: _accent, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Ver gráficos completos',
                      style: TextStyle(
                          color: _textPrimary, fontWeight: FontWeight.bold)),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: _textMuted.withValues(alpha: 0.8)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Conquistas',
            style: TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16)),
        const SizedBox(height: 8),
        if (unlockedAchievements.isEmpty)
          const Text('Nenhuma conquista desbloqueada ainda.',
              style: TextStyle(color: _textMuted, fontSize: 13))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: unlockedAchievements
                .map((a) => Chip(
                      backgroundColor: _surface2,
                      label: Text('${a.emoji} ${a.title}',
                          style: const TextStyle(color: _gold, fontSize: 12)),
                    ))
                .toList(),
          ),
      ],
    );
  }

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
}

// ── Dívidas ───────────────────────────────────────────────────────────────

class _DebtsTab extends StatelessWidget {
  final List<Debt> debts;
  final VoidCallback onAddDebt;
  final ValueChanged<Debt> onEditDebt;
  final ValueChanged<Debt> onDeleteDebt;

  const _DebtsTab({
    required this.debts,
    required this.onAddDebt,
    required this.onEditDebt,
    required this.onDeleteDebt,
  });

  @override
  Widget build(BuildContext context) {
    final active = debts
        .where((d) =>
            d.status != DebtStatus.quitada && d.status != DebtStatus.cancelada)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    if (active.isEmpty) {
      return _emptyState(
        'Nenhuma dívida em aberto',
        'Toque em "+ Dívida" para cadastrar a primeira.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      itemCount: active.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) => _DebtCard(
        debt: active[i],
        onTap: () => onEditDebt(active[i]),
        onDelete: () => onDeleteDebt(active[i]),
      ),
    );
  }
}

// ── Desp. Casa ────────────────────────────────────────────────────────────
//
// Aba dedicada ao controle das despesas domésticas, separada da
// organização das demais despesas financeiras — ver especificação
// "Módulo Financeiro – Nova Aba 'Desp. Casa'". Mesmo padrão visual dos
// cards do Dashboard (seção 3); registro e edição reaproveitam o mesmo
// bottom sheet (`finance_house_expense_sheet.dart`).

class _HouseExpensesTab extends StatelessWidget {
  final Map<String, double> summary;
  final List<HouseExpense> expenses;
  final VoidCallback onAddExpense;
  final ValueChanged<HouseExpense> onEditExpense;
  final ValueChanged<HouseExpense> onDeleteExpense;

  const _HouseExpensesTab({
    required this.summary,
    required this.expenses,
    required this.onAddExpense,
    required this.onEditExpense,
    required this.onDeleteExpense,
  });

  @override
  Widget build(BuildContext context) {
    // Desde a melhoria "Simplificação da Aba 'Desp. Casa'": apenas 2 cards
    // de resumo, sempre visíveis no topo, com totais **escopados a esta
    // aba** (não mais o saldo/receita globais do Dashboard) — ver
    // [FinanceStorageService.loadHouseSummary].
    final receitasCasa = summary['receitasCasa'] ?? 0;
    final despesasCasa = summary['despesasCasa'] ?? 0;
    final now = DateTime.now();
    final thisMonth = expenses
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                title: 'Total de Receitas',
                value: receitasCasa,
                color: _success,
                icon: Icons.arrow_downward_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                title: 'Total de Despesas',
                value: despesasCasa,
                color: _danger,
                icon: Icons.arrow_upward_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Registros deste mês (${thisMonth.length})',
            style: const TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16)),
        const SizedBox(height: 10),
        if (thisMonth.isEmpty)
          const Text(
            'Nenhum registro da casa este mês. Toque em "+" para lançar '
            'uma receita ou despesa.',
            style: TextStyle(color: _textMuted, fontSize: 13),
          )
        else
          for (final e in thisMonth) ...[
            _HouseExpenseTile(
              expense: e,
              onTap: () => onEditExpense(e),
              onLongPress: () => onDeleteExpense(e),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  /// Card de resumo (Total de Receitas / Total de Despesas) — mesmo
  /// padrão visual dos demais cards do módulo Financeiro (ver seção
  /// "Regras de funcionamento" da especificação).
  Widget _summaryCard({
    required String title,
    required double value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _textMuted, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('R\$ ${value.toStringAsFixed(2)}',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 18)),
        ],
      ),
    );
  }
}

/// Item de despesa da casa dentro da própria aba (toque = editar, toque
/// longo = excluir) — ver especificação, seção "Regras de Negócio".
class _HouseExpenseTile extends StatelessWidget {
  final HouseExpense expense;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _HouseExpenseTile({
    required this.expense,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isReceita = expense.type == TransactionType.receita;
    final color = isReceita ? _success : _danger;
    final categoryEmojis =
        isReceita ? kHouseIncomeCategoryEmojis : kHouseExpenseCategoryEmojis;
    final emoji = categoryEmojis[expense.category] ?? '🏠';
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${expense.category} · '
                          '${expense.date.day.toString().padLeft(2, '0')}/'
                          '${expense.date.month.toString().padLeft(2, '0')}'
                          '${expense.note?.isNotEmpty == true ? ' · ${expense.note}' : ''}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textMuted, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      statusBadge(expense.status.label,
                          transactionStatusColor(expense.status)),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${isReceita ? '+' : '-'}R\$ ${expense.amount.toStringAsFixed(2)}',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 13),
            ),
            InkWell(
              onTap: onLongPress,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(Icons.delete_outline_rounded,
                    color: _textMuted.withValues(alpha: 0.7), size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Histórico ─────────────────────────────────────────────────────────────
//
// Unifica transações, metas e dívidas em uma única linha do tempo,
// ordenada da mais recente para a mais antiga. Tocar em qualquer item abre
// o mesmo formulário usado para criá-lo, em modo edição — ver
// doc/CHANGELOG_HELIX_ATUALIZADO.md, "Integração Dashboard/Planejar →
// Histórico".
//
// Regra de exibição para dívidas quitadas (ver
// doc/CHANGELOG_HELIX_HISTORICO_QUITACAO.md): quando uma dívida é marcada
// como `pago`, o card completo da dívida (com progresso, vencimento etc.)
// E o card genérico de transação somem do Histórico. Em seu lugar aparece
// um único registro reduzido (`_PaidDebtHistoryCard`) mostrando somente
// nome, valor pago e status "Pago" — tocando nele ainda é possível abrir a
// dívida em modo edição (inclusive para reverter o pagamento, se preciso).
// Dívidas em aberto/atrasadas (mesmo com pagamento parcial) continuam
// exibindo o card completo normalmente.

enum _HistoryKind { transaction, goal, debt, houseExpense }

/// Valores do filtro "Tipo de Registro" — ver especificação "Novos
/// Filtros no Histórico".
enum _HistoryTypeFilter { todos, receitas, despesas, dividas, despCasa, planejamento }

extension on _HistoryTypeFilter {
  String get label => switch (this) {
        _HistoryTypeFilter.todos => 'Todos',
        _HistoryTypeFilter.receitas => 'Receitas',
        _HistoryTypeFilter.despesas => 'Despesas',
        _HistoryTypeFilter.dividas => 'Dívidas',
        _HistoryTypeFilter.despCasa => 'Despesas Casa',
        _HistoryTypeFilter.planejamento => 'Planejamento',
      };
}

enum _PeriodFilter { todos, hoje, ultimos7, ultimos30, esteMes, mesAnterior, personalizado }

extension on _PeriodFilter {
  String get label => switch (this) {
        _PeriodFilter.todos => 'Qualquer período',
        _PeriodFilter.hoje => 'Hoje',
        _PeriodFilter.ultimos7 => 'Últimos 7 dias',
        _PeriodFilter.ultimos30 => 'Últimos 30 dias',
        _PeriodFilter.esteMes => 'Este mês',
        _PeriodFilter.mesAnterior => 'Mês anterior',
        _PeriodFilter.personalizado => 'Personalizado',
      };
}

class _HistoryEntry {
  final _HistoryKind kind;
  final _HistoryTypeFilter type;
  final String category;
  final DateTime date;
  final Widget card;

  /// Versão normalizada deste registro para a exportação em PDF (ver
  /// melhoria "Exportação de PDF pelo Histórico") — o relatório usa
  /// exatamente os mesmos registros (já filtrados) exibidos na tela.
  final HistoryPdfEntry pdfEntry;

  _HistoryEntry({
    required this.kind,
    required this.type,
    required this.category,
    required this.date,
    required this.card,
    required this.pdfEntry,
  });

  /// Referência "MM/AAAA" usada pelo filtro correspondente.
  String get reference =>
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Aba Histórico — tela exclusiva de CONSULTA e EXCLUSÃO (ver
/// especificação "Alteração da Tela Histórico"). Tocar em um registro não
/// abre mais o formulário de edição: a edição só acontece na aba de
/// origem daquele registro. Também concentra ordenação e filtros
/// combináveis (seção "Novos Filtros no Histórico").
class _HistoryTab extends StatefulWidget {
  final List<Debt> debts;
  final List<FinanceTransaction> transactions;
  final List<SavingsGoal> goals;
  final List<HouseExpense> houseExpenses;
  final ValueChanged<Debt> onDeleteDebt;
  final ValueChanged<FinanceTransaction> onDeleteTransaction;
  final ValueChanged<SavingsGoal> onDeleteGoal;
  final ValueChanged<HouseExpense> onDeleteHouseExpense;
  final Future<void> Function({
    required List<HistoryPdfEntry> entries,
    required String periodLabel,
    required Map<String, String> filterLabels,
  }) onExportReport;

  const _HistoryTab({
    required this.debts,
    required this.transactions,
    required this.goals,
    this.houseExpenses = const [],
    required this.onDeleteDebt,
    required this.onDeleteTransaction,
    required this.onDeleteGoal,
    required this.onDeleteHouseExpense,
    required this.onExportReport,
  });

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  bool _mostRecentFirst = true;
  String _categoryFilter = 'Todas';
  _PeriodFilter _periodFilter = _PeriodFilter.todos;
  DateTimeRange? _customRange;
  String _referenceFilter = 'Todas';
  _HistoryTypeFilter _typeFilter = _HistoryTypeFilter.todos;

  List<_HistoryEntry> _buildAllEntries() {
    final paidDebts = widget.debts.where((d) => d.status == DebtStatus.quitada);
    // Id da transação de pagamento vinculada a cada dívida quitada — usado
    // só para não duplicar a mesma informação como um card de transação
    // genérico logo abaixo (ver FinanceStorageService._debtPaymentTransactionId).
    final paidDebtTxIds = paidDebts.map((d) => 'debt_payment_${d.id}').toSet();
    // Idem para a transação vinculada a cada despesa da casa (ver
    // FinanceStorageService._houseExpenseTransactionId) — desde a
    // melhoria "Desp. Casa usa o saldo principal", toda despesa da casa
    // gera uma transação de despesa correspondente, que já aparece como
    // _HouseExpenseHistoryCard logo abaixo e não deve ser duplicada aqui.
    final houseExpenseTxIds =
        widget.houseExpenses.map((e) => 'house_expense_${e.id}').toSet();

    return <_HistoryEntry>[
      for (final d in widget.debts.where((d) => d.status != DebtStatus.quitada))
        _HistoryEntry(
          kind: _HistoryKind.debt,
          type: _HistoryTypeFilter.dividas,
          category: d.category,
          date: d.dueDate,
          card: _DebtCard(
            debt: d,
            onTap: () => _confirmAndDelete(
              () => widget.onDeleteDebt(d),
            ),
            showStatusBadge: true,
          ),
          // Dívida ainda em aberto: informativa no relatório (valor "a
          // pagar"), sem impactar o saldo do período — o dinheiro ainda
          // não saiu do bolso.
          pdfEntry: HistoryPdfEntry(
            kind: 'Dívida',
            description: d.institution,
            category: d.category,
            date: d.dueDate,
            valueLabel: 'R\$ ${d.remaining.toStringAsFixed(2)} a pagar',
            statusLabel: d.status.label,
          ),
        ),
      for (final d in paidDebts)
        _HistoryEntry(
          kind: _HistoryKind.debt,
          type: _HistoryTypeFilter.dividas,
          category: d.category,
          date: d.dueDate,
          card: _PaidDebtHistoryCard(
            debt: d,
            onTap: () => _confirmAndDelete(() => widget.onDeleteDebt(d)),
          ),
          // Dívida quitada: o pagamento é uma saída real de caixa, então
          // entra nos totais consolidados do relatório.
          pdfEntry: HistoryPdfEntry(
            kind: 'Dívida',
            description: d.institution,
            category: d.category,
            date: d.dueDate,
            valueLabel: '-R\$ ${d.paidAmount.toStringAsFixed(2)}',
            balanceImpact: -d.paidAmount,
            statusLabel: 'Pago',
          ),
        ),
      for (final t in widget.transactions.where(
          (t) => !paidDebtTxIds.contains(t.id) && !houseExpenseTxIds.contains(t.id)))
        _HistoryEntry(
          kind: _HistoryKind.transaction,
          type: t.type == TransactionType.receita
              ? _HistoryTypeFilter.receitas
              : _HistoryTypeFilter.despesas,
          category: t.category,
          date: t.date,
          card: _TransactionHistoryCard(
            transaction: t,
            onTap: () =>
                _confirmAndDelete(() => widget.onDeleteTransaction(t)),
          ),
          pdfEntry: HistoryPdfEntry(
            kind: t.type == TransactionType.receita ? 'Receita' : 'Despesa',
            description: t.description?.isNotEmpty == true
                ? t.description!
                : t.category,
            category: t.category,
            date: t.date,
            valueLabel:
                '${t.type == TransactionType.receita ? '+' : '-'}R\$ ${t.amount.toStringAsFixed(2)}',
            balanceImpact: t.status == TransactionStatus.cancelado
                ? null
                : (t.type == TransactionType.receita ? t.amount : -t.amount),
            statusLabel: t.status.label,
          ),
        ),
      // Metas não têm uma "data" única (são contínuas), então usam o prazo
      // se houver, ou "agora" para aparecerem no topo até terem um prazo —
      // e não têm categoria própria (ficam de fora do filtro "Categoria").
      for (final g in widget.goals)
        _HistoryEntry(
          kind: _HistoryKind.goal,
          type: _HistoryTypeFilter.planejamento,
          category: '',
          date: g.deadline ?? DateTime.now(),
          card: _GoalHistoryCard(
            goal: g,
            onTap: () => _confirmAndDelete(() => widget.onDeleteGoal(g)),
          ),
          // Meta de poupança: informativa (progresso), sem impacto no
          // saldo do período.
          pdfEntry: HistoryPdfEntry(
            kind: 'Meta',
            description: g.name,
            category: '',
            date: g.deadline ?? DateTime.now(),
            valueLabel:
                'R\$ ${g.currentAmount.toStringAsFixed(2)} / R\$ ${g.targetAmount.toStringAsFixed(2)}',
            statusLabel:
                '${g.status.label} (${(g.progress * 100).toStringAsFixed(0)}%)',
          ),
        ),
      // Despesas da casa (aba "Desp. Casa") — aparecem automaticamente no
      // Histórico (ver especificação "Módulo Financeiro – Nova Aba 'Desp.
      // Casa'", seção 5).
      for (final e in widget.houseExpenses)
        _HistoryEntry(
          kind: _HistoryKind.houseExpense,
          type: _HistoryTypeFilter.despCasa,
          category: e.category,
          date: e.date,
          card: _HouseExpenseHistoryCard(
            expense: e,
            onTap: () =>
                _confirmAndDelete(() => widget.onDeleteHouseExpense(e)),
          ),
          pdfEntry: HistoryPdfEntry(
            kind: 'Despesa Casa',
            description: e.description,
            category: e.category,
            date: e.date,
            valueLabel: '-R\$ ${e.amount.toStringAsFixed(2)}',
            balanceImpact:
                e.status == TransactionStatus.cancelado ? null : -e.amount,
            statusLabel: e.status.label,
          ),
        ),
    ];
  }

  /// As telas de origem já pedem confirmação antes de excluir — aqui só
  /// disparamos a mesma ação que o ícone de lixeira das abas de origem.
  void _confirmAndDelete(VoidCallback action) => action();

  List<String> _categoriesFromEntries(List<_HistoryEntry> entries) {
    final set = <String>{
      for (final e in entries)
        if (e.category.isNotEmpty) e.category,
    };
    final list = set.toList()..sort();
    return ['Todas', ...list];
  }

  List<String> _referencesFromEntries(List<_HistoryEntry> entries) {
    final set = <String>{for (final e in entries) e.reference};
    final list = set.toList()
      ..sort((a, b) {
        final pa = a.split('/');
        final pb = b.split('/');
        final da = DateTime(int.parse(pa[1]), int.parse(pa[0]));
        final db = DateTime(int.parse(pb[1]), int.parse(pb[0]));
        return db.compareTo(da);
      });
    return ['Todas', ...list];
  }

  bool _matchesPeriod(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_periodFilter) {
      case _PeriodFilter.todos:
        return true;
      case _PeriodFilter.hoje:
        return date.year == today.year &&
            date.month == today.month &&
            date.day == today.day;
      case _PeriodFilter.ultimos7:
        return !date.isBefore(today.subtract(const Duration(days: 7)));
      case _PeriodFilter.ultimos30:
        return !date.isBefore(today.subtract(const Duration(days: 30)));
      case _PeriodFilter.esteMes:
        return date.year == now.year && date.month == now.month;
      case _PeriodFilter.mesAnterior:
        final prevMonth = DateTime(now.year, now.month - 1);
        return date.year == prevMonth.year && date.month == prevMonth.month;
      case _PeriodFilter.personalizado:
        if (_customRange == null) return true;
        final d = DateTime(date.year, date.month, date.day);
        final start = DateTime(_customRange!.start.year,
            _customRange!.start.month, _customRange!.start.day);
        final end = DateTime(_customRange!.end.year, _customRange!.end.month,
            _customRange!.end.day);
        return !d.isBefore(start) && !d.isAfter(end);
    }
  }

  Future<void> _pickCustomRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _customRange,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
              primary: _accent, surface: _surface2),
        ),
        child: child!,
      ),
    );
    if (range != null) {
      setState(() {
        _customRange = range;
        _periodFilter = _PeriodFilter.personalizado;
      });
    }
  }

  /// Descrição legível do período atualmente selecionado — usada no
  /// cabeçalho do relatório PDF.
  String get _periodLabel {
    if (_periodFilter == _PeriodFilter.personalizado && _customRange != null) {
      final s = _customRange!.start;
      final e = _customRange!.end;
      return '${s.day.toString().padLeft(2, '0')}/${s.month.toString().padLeft(2, '0')}/${s.year} a '
          '${e.day.toString().padLeft(2, '0')}/${e.month.toString().padLeft(2, '0')}/${e.year}';
    }
    return _periodFilter.label;
  }

  /// Exporta o PDF considerando exatamente os registros já filtrados
  /// exibidos na tela (ver melhoria "Exportação de PDF pelo Histórico").
  Future<void> _export(List<_HistoryEntry> filteredEntries) {
    if (filteredEntries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: _surface2,
          content: Text('Nenhum registro para exportar com os filtros atuais.',
              style: TextStyle(color: _textPrimary)),
        ),
      );
      return Future.value();
    }
    return widget.onExportReport(
      entries: filteredEntries.map((e) => e.pdfEntry).toList(),
      periodLabel: _periodLabel,
      filterLabels: {
        'Categoria': _categoryFilter,
        'Referência': _referenceFilter,
        'Tipo de registro': _typeFilter.label,
        'Ordenação': _mostRecentFirst ? 'Mais recentes primeiro' : 'Mais antigos primeiro',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEntries = _buildAllEntries();
    final categories = _categoriesFromEntries(allEntries);
    final references = _referencesFromEntries(allEntries);
    if (!categories.contains(_categoryFilter)) _categoryFilter = 'Todas';
    if (!references.contains(_referenceFilter)) _referenceFilter = 'Todas';

    var entries = allEntries.where((e) {
      if (_categoryFilter != 'Todas' && e.category != _categoryFilter) {
        return false;
      }
      if (_referenceFilter != 'Todas' && e.reference != _referenceFilter) {
        return false;
      }
      if (_typeFilter != _HistoryTypeFilter.todos && e.type != _typeFilter) {
        return false;
      }
      if (!_matchesPeriod(e.date)) return false;
      return true;
    }).toList()
      ..sort((a, b) =>
          _mostRecentFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date));

    return Column(
      children: [
        _filterBar(categories, references, entries),
        Expanded(
          child: allEntries.isEmpty
              ? _emptyState(
                  'Nenhum histórico ainda',
                  'Transações, metas, dívidas e despesas da casa cadastradas '
                  'aparecem aqui.',
                )
              : entries.isEmpty
                  ? _emptyState(
                      'Nenhum resultado',
                      'Nenhum registro corresponde aos filtros selecionados.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => entries[i].card,
                    ),
        ),
      ],
    );
  }

  Widget _filterBar(
      List<String> categories, List<String> references, List<_HistoryEntry> filteredEntries) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Histórico',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16),
                ),
              ),
              // Ações compactas (ícone + tooltip): em telas estreitas, um
              // botão com texto ("Exportar PDF", "Mais recentes") ao lado
              // do título podia estourar a largura da tela. Ícones têm
              // largura fixa e pequena, então nunca transbordam — o rótulo
              // completo continua acessível via toque longo/tooltip.
              _headerIconButton(
                icon: Icons.picture_as_pdf_rounded,
                tooltip: 'Exportar PDF',
                onTap: () => _export(filteredEntries),
              ),
              _headerIconButton(
                icon: _mostRecentFirst
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                tooltip: _mostRecentFirst
                    ? 'Mais recentes primeiro (toque para inverter)'
                    : 'Mais antigos primeiro (toque para inverter)',
                onTap: () =>
                    setState(() => _mostRecentFirst = !_mostRecentFirst),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _dropdownChip<String>(
                  value: _categoryFilter,
                  items: categories,
                  labelBuilder: (v) => v,
                  onChanged: (v) => setState(() => _categoryFilter = v),
                ),
                const SizedBox(width: 8),
                _periodChip(),
                const SizedBox(width: 8),
                _dropdownChip<String>(
                  value: _referenceFilter,
                  items: references,
                  labelBuilder: (v) => v,
                  onChanged: (v) => setState(() => _referenceFilter = v),
                ),
                const SizedBox(width: 8),
                _dropdownChip<_HistoryTypeFilter>(
                  value: _typeFilter,
                  items: _HistoryTypeFilter.values,
                  labelBuilder: (v) => v.label,
                  onChanged: (v) => setState(() => _typeFilter = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  /// Botão compacto de ícone usado no cabeçalho do Histórico — tamanho
  /// fixo e pequeno, então nunca contribui para um overflow horizontal,
  /// diferente de um botão com texto ao lado do título.
  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _surface2,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(icon, color: _accent, size: 18),
        ),
      ),
    );
  }

  Widget _periodChip() {
    return _dropdownChip<_PeriodFilter>(
      value: _periodFilter,
      items: _PeriodFilter.values,
      labelBuilder: (v) => v == _PeriodFilter.personalizado &&
              _customRange != null
          ? '${_customRange!.start.day}/${_customRange!.start.month} - '
              '${_customRange!.end.day}/${_customRange!.end.month}'
          : v.label,
      onChanged: (v) {
        if (v == _PeriodFilter.personalizado) {
          _pickCustomRange();
        } else {
          setState(() => _periodFilter = v);
        }
      },
    );
  }

  Widget _dropdownChip<T>({
    required T value,
    required List<T> items,
    required String Function(T) labelBuilder,
    required ValueChanged<T> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _textMuted.withValues(alpha: 0.2)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          dropdownColor: _surface2,
          isDense: true,
          icon: const Icon(Icons.expand_more_rounded,
              color: _textMuted, size: 16),
          style: const TextStyle(color: _textPrimary, fontSize: 12),
          items: items
              .map((v) => DropdownMenuItem(value: v, child: Text(labelBuilder(v))))
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

/// Registro reduzido de uma dívida já quitada no Histórico: mostra somente
/// nome (instituição), valor pago e o status "Pago" — sem progresso,
/// vencimento ou descrição, que só fazem sentido para dívidas em aberto.
class _PaidDebtHistoryCard extends StatelessWidget {
  final Debt debt;
  final VoidCallback onTap;

  const _PaidDebtHistoryCard({required this.debt, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.check_rounded, color: _success, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    debt.institution,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Pago',
                      style: TextStyle(
                          color: _success,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'R\$ ${debt.paidAmount.toStringAsFixed(2)}',
              style: const TextStyle(
                  color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionHistoryCard extends StatelessWidget {
  final FinanceTransaction transaction;
  final VoidCallback onTap;

  const _TransactionHistoryCard(
      {required this.transaction, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isReceita = transaction.type == TransactionType.receita;
    final color = isReceita ? _success : _danger;
    final emoji = kTransactionCategoryEmojis[transaction.category] ?? '💰';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.description?.isNotEmpty == true
                        ? transaction.description!
                        : transaction.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${transaction.category} · '
                          '${transaction.date.day.toString().padLeft(2, '0')}/'
                          '${transaction.date.month.toString().padLeft(2, '0')}'
                          '${transaction.isFixed ? ' · fixo' : ''}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textMuted, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      statusBadge(transaction.status.label,
                          transactionStatusColor(transaction.status)),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${isReceita ? '+' : '-'}R\$ ${transaction.amount.toStringAsFixed(2)}',
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Card de despesa da casa no Histórico — mesmo padrão visual do
/// `_TransactionHistoryCard`, usando as categorias/emojis próprios da aba
/// "Desp. Casa". Tocar abre o formulário em modo edição.
class _HouseExpenseHistoryCard extends StatelessWidget {
  final HouseExpense expense;
  final VoidCallback onTap;

  const _HouseExpenseHistoryCard({required this.expense, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isReceita = expense.type == TransactionType.receita;
    final color = isReceita ? _success : _danger;
    final categoryEmojis =
        isReceita ? kHouseIncomeCategoryEmojis : kHouseExpenseCategoryEmojis;
    final emoji = categoryEmojis[expense.category] ?? '🏠';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${expense.category} · '
                          '${isReceita ? 'Receita Casa' : 'Desp. Casa'} · '
                          '${expense.date.day.toString().padLeft(2, '0')}/'
                          '${expense.date.month.toString().padLeft(2, '0')}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textMuted, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      statusBadge(expense.status.label,
                          transactionStatusColor(expense.status)),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${isReceita ? '+' : '-'}R\$ ${expense.amount.toStringAsFixed(2)}',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalHistoryCard extends StatelessWidget {
  final SavingsGoal goal;
  final VoidCallback onTap;

  const _GoalHistoryCard({required this.goal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _accent.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Text(goal.emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: _textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Meta · ${(goal.progress * 100).toStringAsFixed(0)}% concluída',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textMuted, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      statusBadge(
                          goal.status.label, planningStatusColor(goal.status)),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              'R\$ ${goal.currentAmount.toStringAsFixed(0)} / ${goal.targetAmount.toStringAsFixed(0)}',
              style: const TextStyle(
                  color: _accent, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}


// ── Planejar ──────────────────────────────────────────────────────────────

class _PlanTab extends StatelessWidget {
  final List<SavingsGoal> goals;
  final double budgetLimit;
  final double monthlyGoal;
  final List<MonthlyBudget> monthlyBudgets;
  final Future<void> Function() onReload;
  final Future<void> Function(SavingsGoal) onContributeGoal;
  final Future<void> Function(SavingsGoal) onEditGoal;
  final Future<void> Function() onAddGoal;
  final Future<void> Function({DateTime? initialReference}) onEditBudget;
  final Future<void> Function(SavingsGoal) onDeleteGoal;

  const _PlanTab({
    required this.goals,
    required this.budgetLimit,
    required this.monthlyGoal,
    required this.monthlyBudgets,
    required this.onReload,
    required this.onContributeGoal,
    required this.onEditGoal,
    required this.onAddGoal,
    required this.onEditBudget,
    required this.onDeleteGoal,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Metas de Poupança',
                style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
            TextButton.icon(
              onPressed: onAddGoal,
              icon: const Icon(Icons.add_rounded, color: _accent, size: 18),
              label: const Text('Nova meta', style: TextStyle(color: _accent)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (goals.isEmpty)
          const Text('Nenhuma meta cadastrada ainda.',
              style: TextStyle(color: _textMuted, fontSize: 13))
        else
          ...goals.map((g) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => onContributeGoal(g),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: _textMuted.withValues(alpha: 0.15)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${g.emoji}  ${g.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: _textPrimary,
                                      fontWeight: FontWeight.bold)),
                            ),
                            InkWell(
                              onTap: () => onEditGoal(g),
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(Icons.edit_rounded,
                                    color: _textMuted, size: 16),
                              ),
                            ),
                            InkWell(
                              onTap: () => onDeleteGoal(g),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.delete_outline_rounded,
                                    color: _textMuted.withValues(alpha: 0.7),
                                    size: 16),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: g.progress,
                            minHeight: 8,
                            backgroundColor: _surface2,
                            valueColor:
                                const AlwaysStoppedAnimation(_accent),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'R\$ ${g.currentAmount.toStringAsFixed(2)} '
                          'de R\$ ${g.targetAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: _textMuted, fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Toque para aportar →',
                            style: TextStyle(
                                color: _accent.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )),
        const SizedBox(height: 24),
        const Text('Orçamento Mensal',
            style: TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16)),
        const SizedBox(height: 4),
        Text(
          'Referência atual: '
          '${kMonthNamesPt[DateTime.now().month - 1]}/${DateTime.now().year}',
          style: const TextStyle(color: _textMuted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => onEditBudget(),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                          'Limite de gastos: R\$ ${budgetLimit.toStringAsFixed(2)}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textPrimary)),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.edit_rounded, color: _textMuted, size: 16),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Meta de economia: R\$ ${monthlyGoal.toStringAsFixed(2)}',
                    style: const TextStyle(color: _textPrimary)),
              ],
            ),
          ),
        ),
        // Histórico de referências cadastradas — ver melhoria
        // "Planejamento por Referência Mensal": permite comparar meses e
        // reabrir/editar orçamentos de competências passadas ou futuras.
        if (monthlyBudgets.length > 1) ...[
          const SizedBox(height: 20),
          const Text('Histórico de orçamentos',
              style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 14)),
          const SizedBox(height: 10),
          ...(List<MonthlyBudget>.from(monthlyBudgets)
                ..sort((a, b) =>
                    DateTime(b.year, b.month).compareTo(DateTime(a.year, a.month))))
              .where((b) =>
                  !b.isSameReference(DateTime.now().year, DateTime.now().month))
              .map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => onEditBudget(
                          initialReference: DateTime(b.year, b.month)),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: _surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: _textMuted.withValues(alpha: 0.12)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(b.referenceLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: _textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13)),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Limite R\$ ${b.budgetLimit.toStringAsFixed(0)} '
                                '· Meta R\$ ${b.monthlyGoal.toStringAsFixed(0)}',
                                textAlign: TextAlign.right,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: _textMuted, fontSize: 11),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded,
                                color: _textMuted, size: 18),
                          ],
                        ),
                      ),
                    ),
                  )),
        ],
      ],
    );
  }
}

// ── Componentes compartilhados ──────────────────────────────────────────

/// Seletor de referência Mês/Ano (sem dia) — ver melhoria "Planejamento
/// por Referência Mensal", campo "Referência". Navega ano a ano e mostra
/// os 12 meses em grade; o mês selecionado (se o ano bater) fica
/// destacado.
class _MonthYearPickerDialog extends StatefulWidget {
  final DateTime initial;
  const _MonthYearPickerDialog({required this.initial});

  @override
  State<_MonthYearPickerDialog> createState() =>
      _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _year;

  @override
  void initState() {
    super.initState();
    _year = widget.initial.year;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      title: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, color: _textMuted),
            onPressed: () => setState(() => _year--),
          ),
          Expanded(
            child: Text('$_year',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _textPrimary, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, color: _textMuted),
            onPressed: () => setState(() => _year++),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      content: SizedBox(
        width: 300,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.6,
          children: List.generate(12, (i) {
            final month = i + 1;
            final selected =
                _year == widget.initial.year && month == widget.initial.month;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () =>
                  Navigator.of(context).pop(DateTime(_year, month)),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? _accent.withValues(alpha: 0.18)
                      : _surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: selected ? _accent : Colors.transparent),
                ),
                child: Text(
                  kMonthNamesPt[i].substring(0, 3),
                  style: TextStyle(
                    color: selected ? _accent : _textPrimary,
                    fontWeight:
                        selected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(color: _textMuted)),
        ),
      ],
    );
  }
}


class _DebtCard extends StatelessWidget {
  final Debt debt;
  final VoidCallback onTap;
  final bool showStatusBadge;
  final VoidCallback? onDelete;

  const _DebtCard({
    required this.debt,
    required this.onTap,
    this.showStatusBadge = false,
    this.onDelete,
  });

  Color get _statusColor {
    switch (debt.status) {
      case DebtStatus.quitada:
        return _success;
      case DebtStatus.cancelada:
        return _textMuted;
      case DebtStatus.atrasada:
        return _danger;
      case DebtStatus.parcialmentePaga:
        return _gold;
      case DebtStatus.aberto:
        return debt.isOverdue ? _danger : _accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    debt.institution,
                    style: const TextStyle(
                        color: _textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
                if (showStatusBadge)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      debt.status.label,
                      style: TextStyle(
                          color: _statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                if (onDelete != null) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: onDelete,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.delete_outline_rounded,
                          color: _textMuted.withValues(alpha: 0.7), size: 18),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(debt.description,
                style: const TextStyle(color: _textMuted, fontSize: 12)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: debt.progress,
                minHeight: 7,
                backgroundColor: _surface2,
                valueColor: AlwaysStoppedAnimation(_statusColor),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'R\$ ${debt.paidAmount.toStringAsFixed(2)} de '
                  'R\$ ${debt.totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(color: _textMuted, fontSize: 12),
                ),
                Text(
                  'Vence ${debt.dueDate.day.toString().padLeft(2, '0')}/'
                  '${debt.dueDate.month.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    color: debt.isOverdue ? _danger : _textMuted,
                    fontSize: 12,
                    fontWeight:
                        debt.isOverdue ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _emptyState(String title, String subtitle) => Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_rounded, color: _textMuted, size: 40),
            const SizedBox(height: 12),
            Text(title,
                style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textMuted, fontSize: 13)),
          ],
        ),
      ),
    );
