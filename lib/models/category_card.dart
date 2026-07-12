import 'dart:convert';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Modelo de Card de Categoria
//
// Ver changelog "Reestruturação dos Cards da Sessão de Foco": cada card
// representa uma categoria personalizada de sessão de foco criada pelo
// usuário (nome + tempo padrão), e guarda os metadados necessários para a
// lista de categorias e para a tela de Histórico: data de criação, data da
// última utilização e quantidade de utilizações.
//
// Diferente da implementação anterior (cards de TEMPO), estes cards
// substituem o antigo botão "+ Personalizado" e vivem na lista de
// categorias, no topo da tela — nunca na barra inferior de sugestões
// rápidas de tempo.
// ─────────────────────────────────────────────────────────────────────────────

class CategoryCard {
  final String id;
  final String name;
  final int minutes; // tempo padrão da sessão para esta categoria
  final int colorValue; // cor atribuída ao card (ARGB)
  final String? emoji; // emoji opcional escolhido na criação/edição
  final DateTime createdAt;
  DateTime? lastUsedAt;
  int useCount;

  CategoryCard({
    required this.id,
    required this.name,
    required this.minutes,
    required this.colorValue,
    this.emoji,
    required this.createdAt,
    this.lastUsedAt,
    this.useCount = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'minutes': minutes,
        'colorValue': colorValue,
        'emoji': emoji,
        'createdAt': createdAt.toIso8601String(),
        'lastUsedAt': lastUsedAt?.toIso8601String(),
        'useCount': useCount,
      };

  factory CategoryCard.fromJson(Map<String, dynamic> json) => CategoryCard(
        id: json['id'] as String,
        name: json['name'] as String,
        minutes: json['minutes'] as int,
        colorValue: json['colorValue'] as int? ?? 0xFF00E5C8,
        emoji: json['emoji'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        lastUsedAt: json['lastUsedAt'] != null
            ? DateTime.parse(json['lastUsedAt'] as String)
            : null,
        useCount: json['useCount'] as int? ?? 0,
      );

  CategoryCard copyWith({
    String? name,
    int? minutes,
    String? emoji,
    bool clearEmoji = false,
  }) =>
      CategoryCard(
        id: id,
        name: name ?? this.name,
        minutes: minutes ?? this.minutes,
        colorValue: colorValue,
        emoji: clearEmoji ? null : (emoji ?? this.emoji),
        createdAt: createdAt,
        lastUsedAt: lastUsedAt,
        useCount: useCount,
      );

  static String encodeList(List<CategoryCard> cards) =>
      jsonEncode(cards.map((c) => c.toJson()).toList());

  static List<CategoryCard> decodeList(String source) {
    final list = jsonDecode(source) as List;
    return list
        .map((e) => CategoryCard.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
