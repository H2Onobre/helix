import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/finance_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// NEXUS — Finance Storage Service (v3)
// ─────────────────────────────────────────────────────────────────────────────

class FinanceStorageService {
  static const _keyTransactions   = 'nexus_finance_transactions';
  static const _keyGoals          = 'nexus_finance_goals';
  static const _keyHabits         = 'nexus_finance_habits';
  static const _keyMissions       = 'nexus_finance_missions';
  static const _keyFinanceStreak  = 'nexus_finance_streak';
  static const _keyFinanceLastDay = 'nexus_finance_last_day';
  static const _keyBudgetLimit    = 'nexus_finance_budget_limit';
  static const _keyDebts          = 'nexus_finance_debts';
  static const _keyAchievements   = 'nexus_finance_achievements';
  static const _keyXpEvents       = 'nexus_finance_xp_events';
  static const _keyMonthlyGoal    = 'nexus_finance_monthly_goal';
  static const _keyHouseExpenses  = 'helix_finance_house_expenses';
  static const _keyHouseIncome    = 'helix_finance_house_income';
  static const _keyCustomCategories = 'helix_finance_custom_categories';
  static const _keyMonthlyBudgets = 'helix_finance_monthly_budgets';

  /// Todas as chaves usadas pelo módulo financeiro — usado por [clearAll].
  static const List<String> _allKeys = [
    _keyTransactions,
    _keyGoals,
    _keyHabits,
    _keyMissions,
    _keyFinanceStreak,
    _keyFinanceLastDay,
    _keyBudgetLimit,
    _keyDebts,
    _keyAchievements,
    _keyXpEvents,
    _keyMonthlyGoal,
    _keyHouseExpenses,
    _keyHouseIncome,
    _keyCustomCategories,
    _keyMonthlyBudgets,
  ];

  /// Decodifica cada string da lista individualmente, **ignorando** (em vez
  /// de lançar exceção) qualquer entrada corrompida ou de um formato antigo
  /// incompatível — por exemplo, dados salvos por uma versão anterior do
  /// app (NEXUS) sob as mesmas chaves. Sem isso, uma única entrada
  /// incompatível derrubava a lista inteira e travava a tela em loading
  /// infinito, pois a Future lançava exceção antes do setState final.
  static List<T> _safeParseList<T>(
    List<String> raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final result = <T>[];
    for (final e in raw) {
      try {
        final decoded = jsonDecode(e);
        if (decoded is Map<String, dynamic>) {
          result.add(fromJson(decoded));
        }
      } catch (_) {
        // Entrada corrompida ou de esquema antigo — ignora e segue.
      }
    }
    return result;
  }

  /// Remove todos os dados do módulo financeiro (transações, dívidas,
  /// metas, hábitos, missões, streak, conquistas e eventos de XP).
  /// Usado como último recurso quando dados legados/corrompidos impedem o
  /// carregamento normal da tela (ver botão "Corrigir dados" no AppBar da
  /// FinanceScreen).
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _allKeys) {
      await prefs.remove(key);
    }
  }

  // ── Transações ────────────────────────────────────────────────────────────

  static Future<List<FinanceTransaction>> loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyTransactions) ?? [];
    return _safeParseList(raw, FinanceTransaction.fromJson)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> saveTransaction(FinanceTransaction tx) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyTransactions) ?? [];
    raw.add(jsonEncode(tx.toJson()));
    await prefs.setStringList(_keyTransactions, raw);
  }

  static Future<void> deleteTransaction(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyTransactions) ?? [];
    raw.removeWhere((e) {
      try {
        final decoded = jsonDecode(e) as Map<String, dynamic>;
        return decoded['id'] == id;
      } catch (_) {
        return false;
      }
    });
    await prefs.setStringList(_keyTransactions, raw);
  }

  /// Atualiza uma transação existente (por `id`) ou adiciona como nova se
  /// o id não for encontrado. Usada pela edição via Histórico.
  static Future<void> updateTransaction(FinanceTransaction updated) async {
    final transactions = await loadTransactions();
    final index = transactions.indexWhere((t) => t.id == updated.id);
    if (index != -1) {
      transactions[index] = updated;
    } else {
      transactions.add(updated);
    }
    final raw = transactions.map((t) => jsonEncode(t.toJson())).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyTransactions, raw);
  }

  // ── Metas ─────────────────────────────────────────────────────────────────

  static Future<List<SavingsGoal>> loadGoals() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyGoals) ?? [];
    return _safeParseList(raw, SavingsGoal.fromJson);
  }

  static Future<void> saveGoals(List<SavingsGoal> goals) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = goals.map((g) => jsonEncode(g.toJson())).toList();
    await prefs.setStringList(_keyGoals, raw);
  }

  /// Atualiza uma meta existente (por `id`) ou adiciona como nova se o id
  /// não for encontrado. Usada pela edição via Histórico/Planejar.
  static Future<void> updateGoal(SavingsGoal updated) async {
    final goals = await loadGoals();
    final index = goals.indexWhere((g) => g.id == updated.id);
    if (index != -1) {
      goals[index] = updated;
    } else {
      goals.add(updated);
    }
    await saveGoals(goals);
  }

  static Future<void> deleteGoal(String id) async {
    final goals = await loadGoals();
    goals.removeWhere((g) => g.id == id);
    await saveGoals(goals);
  }

  // ── Dívidas ───────────────────────────────────────────────────────────────

  static Future<List<Debt>> loadDebts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyDebts) ?? [];
    return _safeParseList(raw, Debt.fromJson)
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  static Future<void> saveDebts(List<Debt> debts) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = debts.map((d) => jsonEncode(d.toJson())).toList();
    await prefs.setStringList(_keyDebts, raw);
  }

  /// Adiciona uma nova dívida à lista existente.
  static Future<void> addDebt(Debt debt) async {
    final debts = await loadDebts();
    debts.add(debt);
    await saveDebts(debts);
  }

  /// Atualiza uma dívida existente (usado pela tela de Histórico) e
  /// dispara a verificação de conquistas relacionadas a dívidas.
  ///
  /// Também sincroniza uma transação vinculada (correção do cálculo do
  /// Dashboard — pagamento de dívida é **saída** financeira, não receita):
  /// sempre que `paidAmount` mudar, a transação de despesa vinculada é
  /// criada/atualizada/removida para refletir exatamente o valor pago até
  /// o momento (total ou parcial), sem depender do `status` da dívida.
  /// Isso cobre automaticamente quitação total, pagamento parcial, edição
  /// do valor pago e reversão de pagamento (paidAmount voltando a 0),
  /// mantendo Receitas inalteradas e Saldo/gráficos sempre coerentes.
  ///
  /// Retorna a lista de conquistas recém-desbloqueadas nesta atualização,
  /// para que a UI possa exibir o feedback (overlay/snackbar) se desejar.
  static Future<List<FinanceAchievement>> updateDebt(Debt updated) async {
    final debts = await loadDebts();
    final index = debts.indexWhere((d) => d.id == updated.id);
    if (index != -1) {
      debts[index] = updated;
    } else {
      debts.add(updated);
    }
    await saveDebts(debts);
    await _syncDebtPaymentTransaction(updated);
    return _checkDebtAchievements(debts);
  }

  /// Id determinístico da transação vinculada ao pagamento de uma dívida —
  /// permite localizá-la depois para atualizar ou remover sem precisar de
  /// um campo extra no modelo de transação.
  static String _debtPaymentTransactionId(String debtId) =>
      'debt_payment_$debtId';

  /// Mantém a transação de **despesa** vinculada ao pagamento de uma dívida
  /// sincronizada com `updated.paidAmount`:
  ///   • paidAmount > 0  → cria/atualiza a transação de despesa com o valor
  ///     pago até agora (total ou parcial). O valor pago sai do saldo
  ///     disponível, exatamente como qualquer outra despesa — nunca soma
  ///     em Receitas.
  ///   • paidAmount == 0 → remove a transação vinculada (pagamento
  ///     revertido ou excluído), restaurando o saldo ao valor anterior.
  static Future<void> _syncDebtPaymentTransaction(Debt updated) async {
    final txId = _debtPaymentTransactionId(updated.id);

    if (updated.paidAmount > 0) {
      await updateTransaction(FinanceTransaction(
        id: txId,
        type: TransactionType.despesa,
        amount: updated.paidAmount,
        category: updated.category,
        description: updated.status == DebtStatus.quitada
            ? 'Dívida quitada: ${updated.institution}'
            : 'Pagamento parcial: ${updated.institution}',
        date: DateTime.now(),
        isFixed: false,
      ));
    } else {
      // paidAmount voltou a 0 (pagamento desfeito/excluído) — remove a
      // transação vinculada; os totais voltam automaticamente ao estado
      // anterior no próximo recálculo do Dashboard.
      await deleteTransaction(txId);
    }
  }

  static Future<void> deleteDebt(String id) async {
    final debts = await loadDebts();
    debts.removeWhere((d) => d.id == id);
    await saveDebts(debts);
    // Remove também a transação de despesa vinculada ao pagamento, se
    // existir, para não deixar um valor "fantasma" nos totais financeiros.
    await deleteTransaction(_debtPaymentTransactionId(id));
  }

  /// Verifica conquistas financeiras relacionadas a dívidas
  /// (ach_first_debt_paid e ach_all_debts_paid), desbloqueando-as e
  /// concedendo XP quando as condições forem atendidas pela primeira vez.
  static Future<List<FinanceAchievement>> _checkDebtAchievements(
    List<Debt> debts,
  ) async {
    final unlockedNow = <FinanceAchievement>[];
    if (debts.isEmpty) return unlockedNow;

    final achievements = await loadAchievements();
    final hasAnyPaid = debts.any((d) => d.status == DebtStatus.quitada);
    final allPaid = debts.every((d) => d.status == DebtStatus.quitada);

    bool changed = false;
    final updated = achievements.map((a) {
      if (a.unlocked) return a;
      final shouldUnlock = (a.id == 'ach_first_debt_paid' && hasAnyPaid) ||
          (a.id == 'ach_all_debts_paid' && allPaid);
      if (shouldUnlock) {
        changed = true;
        final u = a.unlock();
        unlockedNow.add(u);
        return u;
      }
      return a;
    }).toList();

    if (changed) {
      await saveAchievements(updated);
      for (final a in unlockedNow) {
        await addXpEvent(FinanceXpEvent(
          reason: 'Conquista: ${a.title}',
          amount: a.xpReward,
          date: DateTime.now(),
        ));
      }
    }
    return unlockedNow;
  }

  // ── Categorias Personalizadas (por aba) ──────────────────────────────────
  //
  // Ver especificação "Categorias Personalizadas por Aba" — cada aba
  // ([FinanceCategoryScope]) mantém sua própria coleção, isolada das
  // demais. Categorias embutidas (ex.: kTransactionCategoryEmojis) não
  // passam por aqui — só as criadas pelo usuário via "+ Nova Categoria".

  static Future<List<CustomCategory>> loadAllCustomCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyCustomCategories) ?? [];
    return _safeParseList(raw, CustomCategory.fromJson);
  }

  static Future<List<CustomCategory>> loadCustomCategories(
      String scope) async {
    final all = await loadAllCustomCategories();
    return all.where((c) => c.scope == scope).toList();
  }

  static Future<void> _saveAllCustomCategories(
      List<CustomCategory> categories) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = categories.map((c) => jsonEncode(c.toJson())).toList();
    await prefs.setStringList(_keyCustomCategories, raw);
  }

  static Future<CustomCategory> addCustomCategory({
    required String scope,
    required String name,
    required String emoji,
  }) async {
    final all = await loadAllCustomCategories();
    final category = CustomCategory(
      id: 'cat_${DateTime.now().microsecondsSinceEpoch}',
      scope: scope,
      name: name.trim(),
      emoji: emoji,
    );
    all.add(category);
    await _saveAllCustomCategories(all);
    return category;
  }

  /// Renomeia uma categoria personalizada e migra todos os registros que a
  /// utilizavam (na mesma aba) para o novo nome — "sem perder associação
  /// com registros existentes" (seção "Gerenciamento de Categorias").
  static Future<void> renameCustomCategory({
    required String id,
    required String newName,
  }) async {
    final all = await loadAllCustomCategories();
    final index = all.indexWhere((c) => c.id == id);
    if (index == -1) return;
    final oldName = all[index].name;
    final scope = all[index].scope;
    all[index].name = newName.trim();
    await _saveAllCustomCategories(all);
    if (oldName == newName.trim()) return;

    switch (scope) {
      case FinanceCategoryScope.dashboard:
        final txs = await loadTransactions();
        for (final t in txs.where((t) => t.category == oldName)) {
          await updateTransaction(t.copyWith(category: newName.trim()));
        }
        break;
      case FinanceCategoryScope.dividas:
        final debts = await loadDebts();
        for (final d in debts.where((d) => d.category == oldName)) {
          await updateDebt(d.copyWith(category: newName.trim()));
        }
        break;
      case FinanceCategoryScope.despCasa:
        final expenses = await loadHouseExpenses();
        for (final e in expenses.where((e) => e.category == oldName)) {
          await updateHouseExpense(e.copyWith(category: newName.trim()));
        }
        break;
    }
  }

  /// Quantos registros (na aba correspondente ao [scope]) usam a
  /// categoria [name] — usado para bloquear a exclusão quando > 0 (seção
  /// "Excluir").
  static Future<int> countUsageOfCategory({
    required String scope,
    required String name,
  }) async {
    switch (scope) {
      case FinanceCategoryScope.dashboard:
        final txs = await loadTransactions();
        return txs.where((t) => t.category == name).length;
      case FinanceCategoryScope.dividas:
        final debts = await loadDebts();
        return debts.where((d) => d.category == name).length;
      case FinanceCategoryScope.despCasa:
        final expenses = await loadHouseExpenses();
        return expenses.where((e) => e.category == name).length;
      default:
        return 0;
    }
  }

  /// Exclui uma categoria personalizada — só deve ser chamado após
  /// confirmar (via [countUsageOfCategory]) que não há registros
  /// vinculados.
  static Future<void> deleteCustomCategory(String id) async {
    final all = await loadAllCustomCategories();
    all.removeWhere((c) => c.id == id);
    await _saveAllCustomCategories(all);
  }

  // ── Despesas de Casa (aba "Desp. Casa") ──────────────────────────────────
  //
  // Ver especificação "Módulo Financeiro – Nova Aba 'Desp. Casa'" e a
  // melhoria "Desp. Casa usa o saldo principal": desde essa melhoria, cada
  // despesa da casa cadastrada gera automaticamente uma transação de
  // despesa vinculada (ver [_syncHouseExpenseTransaction]), abatendo o
  // valor do mesmo saldo financeiro principal usado pelo Dashboard — não
  // existe mais uma "Receita Casa" configurada separadamente.

  static Future<List<HouseExpense>> loadHouseExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyHouseExpenses) ?? [];
    return _safeParseList(raw, HouseExpense.fromJson)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> _saveHouseExpenses(List<HouseExpense> expenses) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = expenses.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(_keyHouseExpenses, raw);
  }

  static Future<void> addHouseExpense(HouseExpense expense) async {
    final expenses = await loadHouseExpenses();
    expenses.add(expense);
    await _saveHouseExpenses(expenses);
    await _syncHouseExpenseTransaction(expense);
  }

  /// Atualiza um registro existente (por `id`) ou adiciona como novo se o
  /// id não for encontrado — usado pela edição via Histórico ou pela
  /// própria aba Desp. Casa.
  static Future<void> updateHouseExpense(HouseExpense updated) async {
    final expenses = await loadHouseExpenses();
    final index = expenses.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      expenses[index] = updated;
    } else {
      expenses.add(updated);
    }
    await _saveHouseExpenses(expenses);
    await _syncHouseExpenseTransaction(updated);
  }

  static Future<void> deleteHouseExpense(String id) async {
    final expenses = await loadHouseExpenses();
    expenses.removeWhere((e) => e.id == id);
    await _saveHouseExpenses(expenses);
    // Remove a transação de despesa vinculada, devolvendo o valor ao
    // saldo principal (ver melhoria "Desp. Casa usa o saldo principal").
    await deleteTransaction(_houseExpenseTransactionId(id));
  }

  /// Id determinístico da transação vinculada a uma despesa da casa —
  /// mesmo padrão usado para o pagamento de dívidas
  /// ([_debtPaymentTransactionId]).
  static String _houseExpenseTransactionId(String expenseId) =>
      'house_expense_$expenseId';

  /// Mantém uma transação vinculada a cada registro da aba Desp. Casa
  /// (receita ou despesa, ver [HouseExpense.type]), para que o valor seja
  /// somado/abatido do saldo financeiro principal (mesma fonte de saldo
  /// usada pelo Dashboard) — ver melhoria "Desp. Casa usa o saldo
  /// principal". Criar → cria a transação vinculada; editar → atualiza
  /// tipo/valor/categoria/data/descrição/status da transação; excluir →
  /// remove a transação, devolvendo o valor ao saldo (ver
  /// [deleteHouseExpense]).
  static Future<void> _syncHouseExpenseTransaction(
      HouseExpense expense) async {
    final prefix =
        expense.type == TransactionType.receita ? 'Receita Casa' : 'Desp. Casa';
    await updateTransaction(FinanceTransaction(
      id: _houseExpenseTransactionId(expense.id),
      type: expense.type,
      amount: expense.amount,
      category: expense.category,
      description: '$prefix: ${expense.description}',
      date: expense.date,
      isFixed: false,
      status: expense.status,
    ));
  }

  /// Mantido por compatibilidade com dados legados (a chave ainda é
  /// removida por [clearAll]) — desde a melhoria "Desp. Casa usa o saldo
  /// principal", este valor não é mais usado para calcular
  /// [loadHouseSummary]; a UI não oferece mais edição dele.
  static Future<double> loadHouseIncome() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return prefs.getDouble(_keyHouseIncome) ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Ver nota em [loadHouseIncome].
  static Future<void> saveHouseIncome(double income) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyHouseIncome, income);
  }

  /// Totais de Receitas e Despesas do mês corrente **cadastrados na
  /// própria aba Desp. Casa** — ver melhoria "Simplificação da Aba 'Desp.
  /// Casa'". Substitui o antigo resumo de 3 indicadores (saldo/receitas
  /// globais do Dashboard + gastos da casa); agora ambos os totais vêm
  /// exclusivamente dos registros desta aba, somados por [HouseExpense.type]
  /// e desconsiderando registros com status "Cancelado" — mesma regra já
  /// aplicada ao resumo mensal principal ([loadMonthlySummary]).
  static Future<Map<String, double>> loadHouseSummary() async {
    final expenses = await loadHouseExpenses();
    final now = DateTime.now();
    final thisMonth = expenses.where((e) =>
        e.date.year == now.year &&
        e.date.month == now.month &&
        e.status != TransactionStatus.cancelado);
    final receitasCasa = thisMonth
        .where((e) => e.type == TransactionType.receita)
        .fold<double>(0, (sum, e) => sum + e.amount);
    final despesasCasa = thisMonth
        .where((e) => e.type == TransactionType.despesa)
        .fold<double>(0, (sum, e) => sum + e.amount);
    return {
      'receitasCasa': receitasCasa,
      'despesasCasa': despesasCasa,
    };
  }

  // ── Conquistas ────────────────────────────────────────────────────────────

  static Future<List<FinanceAchievement>> loadAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyAchievements) ?? [];
    if (raw.isEmpty) return _defaultAchievements();
    final saved = _safeParseList(raw, FinanceAchievement.fromJson);
    // Merge: preserve unlock state for known ids, add new defaults if missing
    final defaults = _defaultAchievements();
    final savedIds = saved.map((a) => a.id).toSet();
    for (final d in defaults) {
      if (!savedIds.contains(d.id)) saved.add(d);
    }
    return saved;
  }

  static Future<void> saveAchievements(List<FinanceAchievement> achievements) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = achievements.map((a) => jsonEncode(a.toJson())).toList();
    await prefs.setStringList(_keyAchievements, raw);
  }

  static List<FinanceAchievement> _defaultAchievements() => [
    FinanceAchievement(id: 'ach_10_transactions', title: 'Registrador', description: 'Registre 10 transações', emoji: '📝', xpReward: 100),
    FinanceAchievement(id: 'ach_emergency_fund', title: 'Reserva Iniciada', description: 'Crie sua primeira meta de poupança', emoji: '🏦', xpReward: 80),
    FinanceAchievement(id: 'ach_first_positive_month', title: 'Primeiro Azul', description: 'Feche um mês com saldo positivo', emoji: '💚', xpReward: 150),
    FinanceAchievement(id: 'ach_first_debt_paid', title: 'Quitador', description: 'Quite sua primeira dívida', emoji: '✅', xpReward: 200),
    FinanceAchievement(id: 'ach_all_debts_paid', title: 'Livre de Dívidas', description: 'Quite todas as dívidas cadastradas', emoji: '🏆', xpReward: 500),
    FinanceAchievement(id: 'ach_goal_completed', title: 'Meta Batida', description: 'Complete uma meta de poupança', emoji: '🎯', xpReward: 300),
    FinanceAchievement(id: 'ach_no_delay_month', title: 'Sem Atrasos', description: 'Nenhuma dívida vencida no mês', emoji: '⚡', xpReward: 120),
    FinanceAchievement(id: 'ach_streak_7', title: 'Semana Dourada', description: 'Mantenha streak financeiro por 7 dias', emoji: '🔥', xpReward: 200),
    FinanceAchievement(id: 'ach_streak_30', title: 'Mês Lendário', description: 'Mantenha streak financeiro por 30 dias', emoji: '👑', xpReward: 500),
  ];

  // ── Eventos de XP ─────────────────────────────────────────────────────────

  static Future<List<FinanceXpEvent>> loadXpEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyXpEvents) ?? [];
    return _safeParseList(raw, FinanceXpEvent.fromJson)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> addXpEvent(FinanceXpEvent event) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyXpEvents) ?? [];
    raw.add(jsonEncode(event.toJson()));
    // Keep last 100 events
    if (raw.length > 100) raw.removeRange(0, raw.length - 100);
    await prefs.setStringList(_keyXpEvents, raw);
  }

  // ── Hábitos ───────────────────────────────────────────────────────────────

  static Future<List<FinanceHabit>> loadHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyHabits) ?? [];
    if (raw.isEmpty) return _defaultHabits();
    final parsed = _safeParseList(raw, FinanceHabit.fromJson);
    return parsed.isEmpty ? _defaultHabits() : parsed;
  }

  static Future<void> saveHabits(List<FinanceHabit> habits) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = habits.map((h) => jsonEncode(h.toJson())).toList();
    await prefs.setStringList(_keyHabits, raw);
  }

  static List<FinanceHabit> _defaultHabits() => [
    FinanceHabit(id: 'habit_registro', title: 'Registrar Gastos', description: 'Anote pelo menos 1 transação hoje', emoji: '📝', xpReward: 20),
    FinanceHabit(id: 'habit_revisao', title: 'Revisão Diária', description: 'Verifique seu saldo e extrato do dia', emoji: '🔍', xpReward: 15),
    FinanceHabit(id: 'habit_meta', title: 'Aportar na Meta', description: 'Contribua com algum valor para sua meta de poupança', emoji: '🏦', xpReward: 30),
    FinanceHabit(id: 'habit_sem_impulso', title: 'Sem Compras por Impulso', description: 'Passou o dia sem gastos não planejados', emoji: '🛡️', xpReward: 25),
  ];

  // ── Missões financeiras semanais ──────────────────────────────────────────

  static Future<List<FinanceMission>> loadMissions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyMissions) ?? [];
    if (raw.isEmpty) return _defaultMissions();
    final parsed = _safeParseList(raw, FinanceMission.fromJson);
    return parsed.isEmpty ? _defaultMissions() : parsed;
  }

  static Future<void> saveMissions(List<FinanceMission> missions) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = missions.map((m) => jsonEncode(m.toJson())).toList();
    await prefs.setStringList(_keyMissions, raw);
  }

  static List<FinanceMission> _defaultMissions() => [
    FinanceMission(id: 'fm_registro_semanal', title: 'Contador Diligente', description: 'Registre ao menos 5 transações esta semana', emoji: '📊', xpReward: 120),
    FinanceMission(id: 'fm_semana_azul', title: 'Semana no Azul', description: 'Feche a semana com receitas > despesas', emoji: '💰', xpReward: 200),
    FinanceMission(id: 'fm_meta_aporte', title: 'Investidor Iniciante', description: 'Faça pelo menos 1 aporte em uma meta de poupança', emoji: '🚀', xpReward: 150),
    FinanceMission(id: 'fm_habitos', title: 'Disciplina Total', description: 'Complete todos os hábitos financeiros', emoji: '⚡', xpReward: 180),
    FinanceMission(id: 'fm_quitar_divida', title: 'Caça-Dívidas', description: 'Quite pelo menos uma dívida esta semana', emoji: '⚔️', xpReward: 250),
    FinanceMission(id: 'fm_sem_atraso', title: 'Pontual', description: 'Não deixe nenhuma conta vencer esta semana', emoji: '🎯', xpReward: 160),
  ];

  // ── Streak financeiro ─────────────────────────────────────────────────────

  static Future<int> loadFinanceStreak() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return prefs.getInt(_keyFinanceStreak) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<String> loadFinanceLastDay() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return prefs.getString(_keyFinanceLastDay) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> saveFinanceStreak(int streak, String lastDay) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyFinanceStreak, streak);
    await prefs.setString(_keyFinanceLastDay, lastDay);
  }

  // ── Orçamento Mensal por Referência (Mês/Ano) ───────────────────────────
  //
  // Ver melhoria "Planejamento por Referência Mensal": antes, o app tinha
  // um único limite de gastos e uma única meta de economia globais, sempre
  // implicitamente "do mês atual", sem histórico. Agora cada orçamento
  // pertence a uma referência (mês/ano) própria — ver [MonthlyBudget].

  static Future<List<MonthlyBudget>> loadMonthlyBudgets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyMonthlyBudgets);
    if (raw == null) {
      // Migração: quem já tinha um limite/meta configurados no formato
      // antigo (global, sem referência) passa a ter esse valor como o
      // orçamento do mês atual, preservando o dado já cadastrado.
      double legacyLimit = 0, legacyGoal = 0;
      try {
        legacyLimit = prefs.getDouble(_keyBudgetLimit) ?? 0.0;
        legacyGoal = prefs.getDouble(_keyMonthlyGoal) ?? 0.0;
      } catch (_) {
        // Formato legado incompatível — ignora e segue sem migrar.
      }
      if (legacyLimit > 0 || legacyGoal > 0) {
        final now = DateTime.now();
        final migrated = [
          MonthlyBudget(
            year: now.year,
            month: now.month,
            budgetLimit: legacyLimit,
            monthlyGoal: legacyGoal,
          ),
        ];
        await _saveMonthlyBudgets(migrated);
        return migrated;
      }
      return [];
    }
    return _safeParseList(raw, MonthlyBudget.fromJson);
  }

  static Future<void> _saveMonthlyBudgets(List<MonthlyBudget> budgets) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = budgets.map((b) => jsonEncode(b.toJson())).toList();
    await prefs.setStringList(_keyMonthlyBudgets, raw);
  }

  /// Cria o orçamento da referência informada ou **substitui** o já
  /// existente para o mesmo mês/ano — nunca há duas entradas para a mesma
  /// referência (ver seção "Regras" da especificação).
  static Future<void> saveMonthlyBudget(MonthlyBudget budget) async {
    final budgets = await loadMonthlyBudgets();
    budgets.removeWhere((b) => b.isSameReference(budget.year, budget.month));
    budgets.add(budget);
    await _saveMonthlyBudgets(budgets);
  }

  /// Orçamento cadastrado para a referência informada, ou `null` se ainda
  /// não houver um planejamento para aquele mês — usado tanto pelo
  /// Dashboard (mês atual) quanto pelo seletor de referência do modal de
  /// edição, que carrega automaticamente o orçamento ao trocar de mês (ver
  /// "Comportamento esperado" da especificação).
  static MonthlyBudget? findMonthlyBudget(
      List<MonthlyBudget> budgets, int year, int month) {
    for (final b in budgets) {
      if (b.isSameReference(year, month)) return b;
    }
    return null;
  }

  // ── Resumo mensal completo ────────────────────────────────────────────────

  static Future<Map<String, double>> loadMonthlySummary() async {
    final transactions = await loadTransactions();
    final now = DateTime.now();
    final thisMonth = transactions.where(
      (t) =>
          t.date.year == now.year &&
          t.date.month == now.month &&
          // Uma transação cancelada não deve mais impactar o saldo do
          // período — ver seção "2.2 Despesas"/"2.1 Receitas" da
          // especificação de padronização de status.
          t.status != TransactionStatus.cancelado,
    );

    double receitas  = 0;
    double despesas  = 0;
    double fixas     = 0;
    double variaveis = 0;

    for (final t in thisMonth) {
      if (t.type == TransactionType.receita) {
        receitas += t.amount;
      } else {
        despesas += t.amount;
        if (t.isFixed) {
          fixas += t.amount;
        } else {
          variaveis += t.amount;
        }
      }
    }
    return {
      'receitas': receitas,
      'despesas': despesas,
      'saldo': receitas - despesas,
      'fixas': fixas,
      'variaveis': variaveis,
    };
  }

  // ── Contagem de transações desta semana ───────────────────────────────────

  static Future<int> countTransactionsThisWeek() async {
    final transactions = await loadTransactions();
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final start = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
    return transactions.where((t) => t.date.isAfter(start)).length;
  }
}
