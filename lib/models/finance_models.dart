// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Modelos do Módulo Financeiro
// (arquivo restaurado — era importado por finance_storage_service.dart mas
// não estava presente no pacote original)
// ─────────────────────────────────────────────────────────────────────────────

/// Tipo de uma transação financeira.
enum TransactionType { receita, despesa }

// ─────────────────────────────────────────────────────────────────────────────
// Padronização do campo "Status" (ver doc "Padronização dos Registros
// Financeiros"): cada tipo de registro (Receita, Despesa, Dívida,
// Planejamento) tem seu próprio conjunto fechado de status, sempre
// preenchido via lista suspensa (nunca digitação livre) — ver
// [statusOptionsFor] e os seletores nos formulários correspondentes.
// ─────────────────────────────────────────────────────────────────────────────

/// Status de uma transação (Receita ou Despesa). Nem todo valor é válido
/// para todo [TransactionType] — use [statusOptionsFor] para obter apenas
/// as opções cabíveis para o tipo em questão.
enum TransactionStatus { recebido, pago, pendente, atrasado, cancelado }

extension TransactionStatusLabel on TransactionStatus {
  String get label {
    switch (this) {
      case TransactionStatus.recebido:
        return 'Recebido';
      case TransactionStatus.pago:
        return 'Pago';
      case TransactionStatus.pendente:
        return 'Pendente';
      case TransactionStatus.atrasado:
        return 'Atrasado';
      case TransactionStatus.cancelado:
        return 'Cancelado';
    }
  }
}

/// Conjunto de status válidos para o tipo de transação informado — ver
/// seções "2.1 Receitas" e "2.2 Despesas" da especificação.
List<TransactionStatus> statusOptionsFor(TransactionType type) =>
    type == TransactionType.receita
        ? const [
            TransactionStatus.recebido,
            TransactionStatus.pendente,
            TransactionStatus.cancelado,
          ]
        : const [
            TransactionStatus.pago,
            TransactionStatus.pendente,
            TransactionStatus.atrasado,
            TransactionStatus.cancelado,
          ];

/// Status padrão de uma transação nova, de acordo com o tipo: receitas
/// nascem "Recebido" e despesas "Pago" — o caso mais comum ao registrar um
/// lançamento já efetivado.
TransactionStatus defaultStatusFor(TransactionType type) =>
    type == TransactionType.receita
        ? TransactionStatus.recebido
        : TransactionStatus.pago;

/// Interpreta o valor salvo de `status` de uma transação, com
/// compatibilidade retroativa: registros antigos (sem o campo, de antes
/// desta melhoria) recebem o status padrão do seu tipo.
TransactionStatus _parseTransactionStatus(String? raw, TransactionType type) {
  if (raw != null) {
    for (final s in TransactionStatus.values) {
      if (s.name == raw) return s;
    }
  }
  return defaultStatusFor(type);
}

/// Status de uma dívida cadastrada — ver seção "2.3 Dívidas" da
/// especificação de padronização.
enum DebtStatus { aberto, parcialmentePaga, quitada, atrasada, cancelada }

extension DebtStatusLabel on DebtStatus {
  String get label {
    switch (this) {
      case DebtStatus.aberto:
        return 'Em aberto';
      case DebtStatus.parcialmentePaga:
        return 'Parcialmente paga';
      case DebtStatus.quitada:
        return 'Quitada';
      case DebtStatus.atrasada:
        return 'Atrasada';
      case DebtStatus.cancelada:
        return 'Cancelada';
    }
  }
}

/// Interpreta o valor salvo de `status` de uma dívida, migrando os nomes
/// usados antes desta melhoria (`pago` → `quitada`, `atrasado` →
/// `atrasada`) para os novos valores, sem perder o histórico já salvo.
DebtStatus _parseDebtStatus(String? raw) {
  switch (raw) {
    case 'pago':
      return DebtStatus.quitada;
    case 'atrasado':
      return DebtStatus.atrasada;
  }
  for (final s in DebtStatus.values) {
    if (s.name == raw) return s;
  }
  return DebtStatus.aberto;
}

/// Status de um item de Planejamento Financeiro (metas) — ver seção "2.4"
/// da especificação. Diferente dos demais, não altera imediatamente o
/// saldo financeiro; serve apenas para organização e acompanhamento.
enum PlanningStatus { planejado, emAndamento, concluido, cancelado }

extension PlanningStatusLabel on PlanningStatus {
  String get label {
    switch (this) {
      case PlanningStatus.planejado:
        return 'Planejado';
      case PlanningStatus.emAndamento:
        return 'Em andamento';
      case PlanningStatus.concluido:
        return 'Concluído';
      case PlanningStatus.cancelado:
        return 'Cancelado';
    }
  }
}

PlanningStatus _parsePlanningStatus(String? raw) {
  for (final s in PlanningStatus.values) {
    if (s.name == raw) return s;
  }
  return PlanningStatus.planejado;
}

/// Categorias sugeridas de dívida (livre para digitar outra no formulário).
const List<String> kDebtCategoriesSugeridas = [
  'Cartão de Crédito',
  'Empréstimo Pessoal',
  'Financiamento',
  'Cheque Especial',
  'Consórcio',
  'Outros',
];

/// Categorias de transação (receita/despesa) usadas no dashboard.
const Map<String, String> kTransactionCategoryEmojis = {
  'Alimentação': '🍔',
  'Transporte': '🚗',
  'Saúde': '💊',
  'Lazer': '🎮',
  'Moradia': '🏠',
  'Educação': '📚',
  'Assinaturas': '📺',
  'Compras': '🛍️',
  'Salário': '💼',
  'Outros': '📦',
};

class FinanceTransaction {
  final String id;
  final TransactionType type;
  final double amount;
  final String category;
  final String? description;
  final DateTime date;
  final bool isFixed;
  final TransactionStatus status;

  FinanceTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.description,
    required this.date,
    this.isFixed = false,
    TransactionStatus? status,
  }) : status = status ?? defaultStatusFor(type);

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    final type = TransactionType.values.firstWhere(
      (t) => t.name == json['type'],
      orElse: () => TransactionType.despesa,
    );
    return FinanceTransaction(
      id: json['id'] as String,
      type: type,
      amount: (json['amount'] as num).toDouble(),
      category: json['category'] as String? ?? 'Outros',
      description: json['description'] as String?,
      date: DateTime.parse(json['date'] as String),
      isFixed: json['isFixed'] as bool? ?? false,
      status: _parseTransactionStatus(json['status'] as String?, type),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'category': category,
        'description': description,
        'date': date.toIso8601String(),
        'isFixed': isFixed,
        'status': status.name,
      };

  FinanceTransaction copyWith({
    TransactionType? type,
    double? amount,
    String? category,
    String? description,
    DateTime? date,
    bool? isFixed,
    TransactionStatus? status,
  }) =>
      FinanceTransaction(
        id: id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        description: description ?? this.description,
        date: date ?? this.date,
        isFixed: isFixed ?? this.isFixed,
        status: status ?? this.status,
      );
}

class SavingsGoal {
  final String id;
  final String name;
  final String emoji;
  final double targetAmount;
  final double currentAmount;
  final DateTime? deadline;
  final PlanningStatus status;

  SavingsGoal({
    required this.id,
    required this.name,
    required this.emoji,
    required this.targetAmount,
    this.currentAmount = 0,
    this.deadline,
    PlanningStatus? status,
  }) : status = status ?? PlanningStatus.planejado;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (currentAmount / targetAmount).clamp(0.0, 1.0).toDouble();

  SavingsGoal copyWith({double? currentAmount, PlanningStatus? status}) =>
      SavingsGoal(
        id: id,
        name: name,
        emoji: emoji,
        targetAmount: targetAmount,
        currentAmount: currentAmount ?? this.currentAmount,
        deadline: deadline,
        status: status ?? this.status,
      );

  factory SavingsGoal.fromJson(Map<String, dynamic> json) => SavingsGoal(
        id: json['id'] as String,
        name: json['name'] as String,
        emoji: json['emoji'] as String? ?? '🎯',
        targetAmount: (json['targetAmount'] as num).toDouble(),
        currentAmount: (json['currentAmount'] as num?)?.toDouble() ?? 0,
        deadline: json['deadline'] != null
            ? DateTime.parse(json['deadline'] as String)
            : null,
        status: _parsePlanningStatus(json['status'] as String?),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'targetAmount': targetAmount,
        'currentAmount': currentAmount,
        'deadline': deadline?.toIso8601String(),
        'status': status.name,
      };
}

/// Dívida cadastrada pelo usuário.
///
/// Campos editáveis pela tela de Histórico (conforme auditoria HELIX):
/// instituição, descrição, categoria, valor total, valor pago,
/// data de vencimento, observações e status.
class Debt {
  final String id;
  final String institution;
  final String description;
  final String category;
  final double totalAmount;
  final double paidAmount;
  final DateTime dueDate;
  final String? notes;
  final DebtStatus status;

  Debt({
    required this.id,
    required this.institution,
    required this.description,
    required this.category,
    required this.totalAmount,
    this.paidAmount = 0,
    required this.dueDate,
    this.notes,
    this.status = DebtStatus.aberto,
  });

  double get remaining => (totalAmount - paidAmount).clamp(0, totalAmount).toDouble();

  double get progress =>
      totalAmount <= 0 ? 0.0 : (paidAmount / totalAmount).clamp(0.0, 1.0).toDouble();

  bool get isOverdue =>
      status != DebtStatus.quitada &&
      status != DebtStatus.cancelada &&
      dueDate.isBefore(DateTime.now());

  Debt copyWith({
    String? institution,
    String? description,
    String? category,
    double? totalAmount,
    double? paidAmount,
    DateTime? dueDate,
    String? notes,
    DebtStatus? status,
  }) {
    return Debt(
      id: id,
      institution: institution ?? this.institution,
      description: description ?? this.description,
      category: category ?? this.category,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      dueDate: dueDate ?? this.dueDate,
      notes: notes ?? this.notes,
      status: status ?? this.status,
    );
  }

  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
        id: json['id'] as String,
        institution: json['institution'] as String? ?? '',
        description: json['description'] as String? ?? '',
        category: json['category'] as String? ?? 'Outros',
        totalAmount: (json['totalAmount'] as num).toDouble(),
        paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
        dueDate: DateTime.parse(json['dueDate'] as String),
        notes: json['notes'] as String?,
        status: _parseDebtStatus(json['status'] as String?),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'institution': institution,
        'description': description,
        'category': category,
        'totalAmount': totalAmount,
        'paidAmount': paidAmount,
        'dueDate': dueDate.toIso8601String(),
        'notes': notes,
        'status': status.name,
      };
}

class FinanceAchievement {
  final String id;
  final String title;
  final String description;
  final String emoji;
  final int xpReward;
  final bool unlocked;
  final DateTime? unlockedDate;

  FinanceAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.xpReward,
    this.unlocked = false,
    this.unlockedDate,
  });

  FinanceAchievement unlock() => FinanceAchievement(
        id: id,
        title: title,
        description: description,
        emoji: emoji,
        xpReward: xpReward,
        unlocked: true,
        unlockedDate: DateTime.now(),
      );

  factory FinanceAchievement.fromJson(Map<String, dynamic> json) =>
      FinanceAchievement(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        emoji: json['emoji'] as String? ?? '🏆',
        xpReward: json['xpReward'] as int? ?? 0,
        unlocked: json['unlocked'] as bool? ?? false,
        unlockedDate: json['unlockedDate'] != null
            ? DateTime.parse(json['unlockedDate'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'emoji': emoji,
        'xpReward': xpReward,
        'unlocked': unlocked,
        'unlockedDate': unlockedDate?.toIso8601String(),
      };
}

/// Categorias sugeridas para despesas domésticas (aba "Desp. Casa"),
/// distintas das categorias gerais de transação — livre para digitar
/// outra no formulário.
const Map<String, String> kHouseExpenseCategoryEmojis = {
  'Água': '💧',
  'Energia': '⚡',
  'Internet': '🌐',
  'Aluguel/Condomínio': '🏠',
  'Gás': '🔥',
  'IPTU': '📄',
  'Manutenção': '🔧',
  'Limpeza': '🧹',
  'Outros': '📦',
};

/// Categorias sugeridas para receitas registradas na aba "Desp. Casa" —
/// ver melhoria "Simplificação da Aba 'Desp. Casa'" (card "Total de
/// Receitas").
const Map<String, String> kHouseIncomeCategoryEmojis = {
  'Salário': '💼',
  'Renda Extra': '💵',
  'Reembolso': '↩️',
  'Ajuda/Divisão de Contas': '🤝',
  'Outros': '📦',
};

/// Despesa doméstica cadastrada na aba "Desp. Casa" — ver especificação
/// "Módulo Financeiro – Nova Aba 'Desp. Casa'". Vive em um storage próprio
/// (`FinanceStorageService` — chave dedicada), separado das transações
/// gerais do Dashboard, mas aparece automaticamente no Histórico.
///
/// Desde a melhoria "Simplificação da Aba 'Desp. Casa'", a aba passou a
/// aceitar também **receitas** (ex.: reembolso, divisão de contas), não só
/// despesas — por isso o campo [type]. O nome da classe é mantido por
/// compatibilidade com os dados já salvos.
class HouseExpense {
  final String id;
  final TransactionType type;
  final String category;
  final String description;
  final double amount;
  final DateTime date;
  final String? note;
  final TransactionStatus status;

  HouseExpense({
    required this.id,
    TransactionType? type,
    required this.category,
    required this.description,
    required this.amount,
    required this.date,
    this.note,
    TransactionStatus? status,
  })  : type = type ?? TransactionType.despesa,
        status = status ?? defaultStatusFor(type ?? TransactionType.despesa);

  /// Referência mês/ano no formato "MM/AAAA", usada para agrupar os
  /// registros no relatório PDF (seção 6 da especificação).
  String get reference =>
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  HouseExpense copyWith({
    TransactionType? type,
    String? category,
    String? description,
    double? amount,
    DateTime? date,
    String? note,
    bool clearNote = false,
    TransactionStatus? status,
  }) =>
      HouseExpense(
        id: id,
        type: type ?? this.type,
        category: category ?? this.category,
        description: description ?? this.description,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        note: clearNote ? null : (note ?? this.note),
        status: status ?? this.status,
      );

  factory HouseExpense.fromJson(Map<String, dynamic> json) {
    final type = TransactionType.values.firstWhere(
      (t) => t.name == json['type'],
      // Registros salvos antes desta melhoria não tinham `type`: eram
      // sempre despesas.
      orElse: () => TransactionType.despesa,
    );
    return HouseExpense(
      id: json['id'] as String,
      type: type,
      category: json['category'] as String? ?? 'Outros',
      description: json['description'] as String? ?? '',
      amount: (json['amount'] as num).toDouble(),
      date: DateTime.parse(json['date'] as String),
      note: json['note'] as String?,
      status: _parseTransactionStatus(json['status'] as String?, type),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'category': category,
        'description': description,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
        'status': status.name,
      };
}

/// Emojis disponíveis ao criar uma categoria personalizada (qualquer aba).
const List<String> kCategoryEmojiChoices = [
  '💰', '🍔', '🚌', '🏥', '🛒', '⚡', '💧', '🌐',
  '🏠', '🔥', '📄', '🔧', '🧹', '🎓', '🎮', '✈️',
  '🐾', '🎁', '📦', '💼', '🏋️', '📱', '🎬', '☕',
];

/// Categoria personalizada criada pelo usuário em uma aba específica do
/// módulo Financeiro — ver especificação "Categorias Personalizadas por
/// Aba". Cada aba ([scope]) mantém sua própria coleção, isolada das
/// demais (seção "Escopo das categorias").
class CustomCategory {
  final String id;
  final String scope;
  String name;
  String emoji;

  CustomCategory({
    required this.id,
    required this.scope,
    required this.name,
    required this.emoji,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'scope': scope, 'name': name, 'emoji': emoji};

  factory CustomCategory.fromJson(Map<String, dynamic> json) =>
      CustomCategory(
        id: json['id'] as String,
        scope: json['scope'] as String,
        name: json['name'] as String,
        emoji: json['emoji'] as String? ?? '📦',
      );
}

/// Identificadores de escopo usados por [CustomCategory] — um por aba com
/// campo de Categoria.
class FinanceCategoryScope {
  static const dashboard = 'dashboard';
  static const dividas = 'dividas';
  static const despCasa = 'despcasa';

  static const Map<String, String> labels = {
    dashboard: 'Dashboard',
    dividas: 'Dívidas',
    despCasa: 'Desp. Casa',
  };
}

class FinanceXpEvent {
  final String reason;
  final int amount;
  final DateTime date;

  FinanceXpEvent({
    required this.reason,
    required this.amount,
    required this.date,
  });

  factory FinanceXpEvent.fromJson(Map<String, dynamic> json) =>
      FinanceXpEvent(
        reason: json['reason'] as String,
        amount: json['amount'] as int,
        date: DateTime.parse(json['date'] as String),
      );

  Map<String, dynamic> toJson() => {
        'reason': reason,
        'amount': amount,
        'date': date.toIso8601String(),
      };
}

class FinanceHabit {
  final String id;
  final String title;
  final String description;
  final String emoji;
  final int xpReward;
  final bool completedToday;

  FinanceHabit({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.xpReward,
    this.completedToday = false,
  });

  factory FinanceHabit.fromJson(Map<String, dynamic> json) => FinanceHabit(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        emoji: json['emoji'] as String? ?? '✅',
        xpReward: json['xpReward'] as int? ?? 0,
        completedToday: json['completedToday'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'emoji': emoji,
        'xpReward': xpReward,
        'completedToday': completedToday,
      };
}

class FinanceMission {
  final String id;
  final String title;
  final String description;
  final String emoji;
  final int xpReward;
  final bool completed;

  FinanceMission({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.xpReward,
    this.completed = false,
  });

  factory FinanceMission.fromJson(Map<String, dynamic> json) =>
      FinanceMission(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        emoji: json['emoji'] as String? ?? '⚡',
        xpReward: json['xpReward'] as int? ?? 0,
        completed: json['completed'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'emoji': emoji,
        'xpReward': xpReward,
        'completed': completed,
      };
}

/// Nomes dos meses em português, usados pelo seletor de referência do
/// Orçamento Mensal (ver melhoria "Planejamento por Referência Mensal").
const List<String> kMonthNamesPt = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

/// Orçamento Mensal (limite de gastos + meta de economia) associado a uma
/// referência de competência (mês/ano) — ver melhoria "Planejamento por
/// Referência Mensal". Cada referência tem no máximo um orçamento: ao
/// salvar, o registro existente da mesma referência é substituído (ver
/// `FinanceStorageService.saveMonthlyBudget`), nunca duplicado.
class MonthlyBudget {
  final int year;
  final int month;
  final double budgetLimit;
  final double monthlyGoal;

  MonthlyBudget({
    required this.year,
    required this.month,
    required this.budgetLimit,
    required this.monthlyGoal,
  });

  /// Identificador determinístico — uma referência (mês/ano) tem no
  /// máximo um orçamento.
  String get id => '$year-${month.toString().padLeft(2, '0')}';

  /// Rótulo legível da referência, ex.: "Julho/2026".
  String get referenceLabel => '${kMonthNamesPt[month - 1]}/$year';

  bool isSameReference(int otherYear, int otherMonth) =>
      year == otherYear && month == otherMonth;

  factory MonthlyBudget.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return MonthlyBudget(
      year: json['year'] as int? ?? now.year,
      month: json['month'] as int? ?? now.month,
      budgetLimit: (json['budgetLimit'] as num?)?.toDouble() ?? 0,
      monthlyGoal: (json['monthlyGoal'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'year': year,
        'month': month,
        'budgetLimit': budgetLimit,
        'monthlyGoal': monthlyGoal,
      };
}
