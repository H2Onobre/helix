import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category_card.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — CategoryCardsService
//
// Serviço Singleton responsável pelos cards de categoria PERSONALIZADOS da
// FocusScreen — ver changelog "Reestruturação dos Cards da Sessão de Foco".
//
//   • Vivem na lista SUPERIOR de categorias (junto às categorias fixas:
//     Concurso Público, Trabalho, CNH, Leitura, Descanso Estratégico) — não
//     na barra inferior de sugestões rápidas de tempo.
//   • O card "+ Novo Card" abre a criação de uma nova categoria (nome +
//     tempo padrão) e substitui o antigo botão "+ Personalizado".
//   • Todos os cards permanecem armazenados permanentemente, com nome,
//     tempo padrão, data de criação, data da última utilização e
//     quantidade de utilizações — sem expurgo automático por inatividade;
//     a única forma de remoção é manual, pela tela de Histórico.
// ─────────────────────────────────────────────────────────────────────────────

class CategoryCardsService extends ChangeNotifier {
  CategoryCardsService._();
  static final CategoryCardsService instance = CategoryCardsService._();

  static const _keyCards = 'category_cards_v1';

  /// Paleta usada para colorir novos cards personalizados, em rotação.
  static const List<int> _palette = [
    0xFF00E5C8, // accent
    0xFFF59E0B,
    0xFF6366F1,
    0xFF10B981,
    0xFFEC4899,
    0xFF8B5CF6,
  ];

  List<CategoryCard> _cards = [];
  bool _restored = false;

  List<CategoryCard> get allCards => List.unmodifiable(_cards);

  /// Cards ordenados por utilização mais recente (e, na ausência de uso,
  /// pela ordem de criação) — usado para popular a lista de categorias.
  List<CategoryCard> get orderedCards {
    final sorted = [..._cards]..sort(_byRecencyThenCreation);
    return sorted;
  }

  int _byRecencyThenCreation(CategoryCard a, CategoryCard b) {
    final aUsed = a.lastUsedAt;
    final bUsed = b.lastUsedAt;
    if (aUsed != null && bUsed != null) return bUsed.compareTo(aUsed);
    if (aUsed != null) return -1;
    if (bUsed != null) return 1;
    return a.createdAt.compareTo(b.createdAt);
  }

  /// Carrega os cards persistidos. Deve ser chamado uma vez no main(),
  /// antes de runApp() — mesmo padrão de FocusSessionService.restore().
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_keyCards);
    if (stored != null) {
      try {
        _cards = CategoryCard.decodeList(stored);
      } catch (_) {
        _cards = [];
      }
    }
    _restored = true;
    notifyListeners();
  }

  /// Cria uma nova categoria personalizada ("+ Novo Card"). Aparece
  /// imediatamente na lista de categorias e fica disponível para iniciar
  /// novas sessões.
  Future<CategoryCard> createCustomCard({
    required String name,
    required int minutes,
    String? emoji,
  }) async {
    final now = DateTime.now();
    final color = _palette[_cards.length % _palette.length];
    final card = CategoryCard(
      id: 'custom_${now.microsecondsSinceEpoch}',
      name: name.trim(),
      minutes: minutes,
      colorValue: color,
      emoji: emoji,
      createdAt: now,
    );
    _cards.add(card);
    await _persist();
    notifyListeners();
    return card;
  }

  /// Edita um card de categoria existente (nome, tempo padrão e/ou
  /// emoji). Acessível ao tocar em um card já criado — ver changelog
  /// "Reestruturação dos Cards da Sessão de Foco".
  Future<CategoryCard?> updateCard({
    required String cardId,
    required String name,
    required int minutes,
    String? emoji,
    bool clearEmoji = false,
  }) async {
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx == -1) return null;
    final updated = _cards[idx].copyWith(
      name: name,
      minutes: minutes,
      emoji: emoji,
      clearEmoji: clearEmoji,
    );
    _cards[idx] = updated;
    await _persist();
    notifyListeners();
    return updated;
  }

  /// Registra o uso de um card. Deve ser chamado ao **iniciar uma sessão**
  /// com ele (não apenas ao selecioná-lo na tela).
  Future<void> recordUsage(String cardId) async {
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx == -1) return;
    _cards[idx].lastUsedAt = DateTime.now();
    _cards[idx].useCount += 1;
    await _persist();
    notifyListeners();
  }

  /// Exclusão manual (usada na tela de Histórico, via toque longo). Não há
  /// remoção automática — todos os cards permanecem até serem excluídos
  /// manualmente pelo usuário.
  Future<void> deleteCard(String cardId) async {
    _cards.removeWhere((c) => c.id == cardId);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    if (!_restored) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCards, CategoryCard.encodeList(_cards));
  }
}
