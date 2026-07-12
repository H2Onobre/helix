import 'package:flutter/material.dart';
import '../models/category_card.dart';
import '../services/category_cards_service.dart';
import '../services/focus_session_service.dart';
import '../services/missions_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../theme/helix_theme.dart';
import 'category_cards_history_screen.dart';

/// Sessão de Foco — agora apenas uma "janela" sobre o estado vivo em
/// [FocusSessionService.instance]. A tela nunca controla o cronômetro
/// diretamente (seção 3 de doc/Melhorias_Sessao_Foco_HELIX_Atualizado.md):
/// ela só lê o estado e chama configure()/start()/pause()/resume()/cancel().
/// Isso é o que permite o cronômetro sobreviver a navegação entre abas —
/// ver o indicador global em main.dart (HelixShell).
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  final _service = FocusSessionService.instance;
  final _cardsService = CategoryCardsService.instance;
  bool _completing = false;

  // Estado de configuração local — só é relevante enquanto notStarted;
  // uma vez iniciada, a sessão passa a viver inteiramente no serviço.
  FocusCategory _pendingCategory = FocusCategory.trabalho;
  int _pendingDuration = 25;

  /// Card de categoria PERSONALIZADO selecionado atualmente (ver changelog
  /// "Reestruturação dos Cards da Sessão de Foco") — null quando uma
  /// categoria fixa está selecionada. Mutuamente exclusivo com
  /// [_pendingCategory].
  CategoryCard? _pendingCustomCard;

  @override
  void initState() {
    super.initState();
    _pendingCategory =
        _service.isCustomCategory ? FocusCategory.trabalho : _service.category;
    _pendingDuration = _service.durationMinutes;
    if (_service.isCustomCategory) {
      for (final c in _cardsService.allCards) {
        if (c.name == _service.customLabel) {
          _pendingCustomCard = c;
          break;
        }
      }
    }
    _service.addListener(_onServiceChanged);
    _cardsService.addListener(_onCardsChanged);
    // Se o app foi reaberto com o tempo já esgotado (ver
    // FocusSessionService.restore()), finaliza assim que a tela aparece.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAutoComplete());
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    _cardsService.removeListener(_onCardsChanged);
    super.dispose();
  }

  void _onCardsChanged() {
    if (mounted) setState(() {});
  }

  void _onServiceChanged() {
    _checkAutoComplete();
    if (mounted) setState(() {});
  }

  void _checkAutoComplete() {
    if (_service.isTimeUp && !_completing) {
      _completing = true;
      _completeSession();
    }
  }

  /// FocusScreen._xpDaSessao (mesma fórmula original, seção 4.1 do
  /// doc.txt). Categorias personalizadas nunca têm bônus de XP.
  int _xpDaSessao(bool hasXpBonus, int minutos) {
    final base = ((minutos / 25) * 10).round().clamp(5, 50).toInt();
    return hasXpBonus ? (base * 1.3).round() : base;
  }

  /// Finalização (seção 6): registra sessão, concede XP, atualiza nível,
  /// streak, missões, e envia notificação local. Depois disso a sessão
  /// fica bloqueada para edição permanentemente — FocusSessionService.finish()
  /// já move o estado para `completed`.
  Future<void> _completeSession() async {
    final category = _service.category;
    final minutes = _service.durationMinutes;
    final hasXpBonus = _service.isCustomCategory ? false : category.hasXpBonus;
    final xp = _xpDaSessao(hasXpBonus, minutes);

    await StorageService.registerSession(
      category: _service.displayStorageKey,
      minutes: minutes,
      xp: xp,
    );
    final gains = await StorageService.gainNexusXp(xp);
    final newlyCompletedMissions = await MissionsService.registerFocusSession(
      category: category,
      minutes: minutes,
    );
    await _service.finish(xpEarned: xp);

    try {
      await NotificationService.showSessionComplete(
        categoryLabel: _service.lastCompletedLabel,
        minutes: minutes,
        xp: xp,
      );
    } catch (_) {
      // Notificação é um "extra" — nunca deve travar a finalização da
      // sessão se a plataforma não suportar.
    }

    _completing = false;
    if (!mounted) return;

    if (gains['leveledUp'] == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: HelixColors.surface2,
          content: Text(
            '🎉 Você subiu para o nível ${gains['level']}!',
            style: const TextStyle(
                color: HelixColors.gold, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    if (newlyCompletedMissions.isNotEmpty) {
      final titles =
          newlyCompletedMissions.map((m) => m.definition.title).join(', ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: HelixColors.surface2,
          content: Text('🏆 Missão concluída: $titles',
              style: const TextStyle(color: HelixColors.success)),
        ),
      );
    }
  }

  void _selectCustomCard(CategoryCard card) {
    if (!_service.isEditable) return;
    setState(() {
      _pendingCustomCard = card;
      _pendingDuration = card.minutes;
    });
  }

  void _selectCategory(FocusCategory category) {
    if (!_service.isEditable) return;
    setState(() {
      _pendingCategory = category;
      _pendingCustomCard = null;
    });
  }

  void _selectDuration(int minutes) {
    if (!_service.isEditable) return;
    setState(() => _pendingDuration = minutes);
  }

  Future<void> _openCreateCustomCardDialog() async {
    if (!_service.isEditable) return;
    final result = await showDialog<_CardFormResult>(
      context: context,
      builder: (_) => const _CategoryCardFormDialog(),
    );
    if (result == null || result.delete) return;
    final card = await _cardsService.createCustomCard(
      name: result.name,
      minutes: result.minutes,
      emoji: result.emoji,
    );
    if (!mounted) return;
    setState(() {
      _pendingCustomCard = card;
      _pendingDuration = card.minutes;
    });
  }

  /// Editar um card de categoria já existente (ver changelog
  /// "Reestruturação dos Cards da Sessão de Foco") — acessível ao tocar
  /// em um card já criado na lista de categorias, ou na tela de
  /// Histórico.
  Future<void> _openEditCustomCardDialog(CategoryCard card) async {
    if (!_service.isEditable) return;
    final result = await showDialog<_CardFormResult>(
      context: context,
      builder: (_) => _CategoryCardFormDialog(existing: card),
    );
    if (result == null) return;
    if (result.delete) {
      await _cardsService.deleteCard(card.id);
      if (!mounted) return;
      if (_pendingCustomCard?.id == card.id) {
        setState(() {
          _pendingCustomCard = null;
          _pendingCategory = FocusCategory.trabalho;
        });
      }
      return;
    }
    final updated = await _cardsService.updateCard(
      cardId: card.id,
      name: result.name,
      minutes: result.minutes,
      emoji: result.emoji,
      clearEmoji: result.emoji == null,
    );
    if (!mounted || updated == null) return;
    if (_pendingCustomCard?.id == card.id) {
      setState(() {
        _pendingCustomCard = updated;
        _pendingDuration = updated.minutes;
      });
    }
  }

  Future<void> _openHistory() async {
    final selected = await Navigator.of(context).push<CategoryCard>(
      MaterialPageRoute(builder: (_) => const CategoryCardsHistoryScreen()),
    );
    if (selected == null || !mounted) return;
    _selectCustomCard(selected);
  }

  Future<void> _start() async {
    // Registra o uso do card apenas ao iniciar a sessão (não ao apenas
    // selecioná-lo) — é isso que faz a categoria personalizada subir para
    // o topo da ordenação por recência (changelog "Reestruturação dos
    // Cards da Sessão de Foco").
    final custom = _pendingCustomCard;
    if (custom != null) {
      await _cardsService.recordUsage(custom.id);
      _service.configure(
        category: FocusCategory.trabalho,
        durationMinutes: _pendingDuration,
        customLabel: custom.name,
        customColorValue: custom.colorValue,
        customStorageKey: custom.name,
        customEmoji: custom.emoji,
      );
    } else {
      _service.configure(
          category: _pendingCategory, durationMinutes: _pendingDuration);
    }
    await _service.start();
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HelixColors.surface,
        title: const Text('Cancelar sessão?',
            style: TextStyle(color: HelixColors.textPrimary)),
        content: const Text(
          'O progresso desta sessão será perdido e nenhum XP será '
          'concedido. Esta ação não pode ser desfeita.',
          style: TextStyle(color: HelixColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Voltar',
                style: TextStyle(color: HelixColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancelar sessão',
                style: TextStyle(color: HelixColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _service.cancel();
      setState(() {
        _pendingCategory =
            _service.isCustomCategory ? FocusCategory.trabalho : _service.category;
        _pendingDuration = _service.durationMinutes;
        _pendingCustomCard = null;
      });
    }
  }

  void _newSession() {
    _service.resetToNotStarted();
    setState(() {
      _pendingCategory =
          _service.isCustomCategory ? FocusCategory.trabalho : _service.category;
      _pendingDuration = _service.durationMinutes;
      _pendingCustomCard = null;
    });
  }

  Color get _pendingColor => _pendingCustomCard != null
      ? Color(_pendingCustomCard!.colorValue)
      : _pendingCategory.color;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HelixColors.bg,
      appBar: AppBar(
        backgroundColor: HelixColors.bg,
        elevation: 0,
        title: const Text('Sessão de Foco',
            style: TextStyle(color: HelixColors.textPrimary)),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded,
                color: HelixColors.textMuted),
            tooltip: 'Histórico de Cards',
            onPressed: _openHistory,
          ),
        ],
      ),
      body: switch (_service.state) {
        FocusSessionState.notStarted => _buildConfigView(),
        FocusSessionState.running ||
        FocusSessionState.paused =>
          _buildActiveView(),
        FocusSessionState.completed => _buildCompletedView(),
      },
    );
  }

  // ── Não iniciada — configuração livre ────────────────────────────────

  Widget _buildConfigView() {
    final hasXpBonus =
        _pendingCustomCard != null ? false : _pendingCategory.hasXpBonus;
    final xpPrevisto = _xpDaSessao(hasXpBonus, _pendingDuration);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _categorySelector(
          selectedCategory: _pendingCustomCard == null ? _pendingCategory : null,
          selectedCustomCard: _pendingCustomCard,
          locked: false,
        ),
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: CircularProgressIndicator(
                    value: 0,
                    strokeWidth: 10,
                    backgroundColor: HelixColors.surface2,
                    valueColor: AlwaysStoppedAnimation(_pendingColor),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_formatMinutes(_pendingDuration),
                        style: const TextStyle(
                            color: HelixColors.textPrimary,
                            fontSize: 36,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(
                      '+$xpPrevisto XP previsto',
                      style: const TextStyle(
                          color: HelixColors.gold,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        _timeQuickPicker(),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _start,
            style: ElevatedButton.styleFrom(
              backgroundColor: _pendingColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Iniciar Sessão',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  // ── Em andamento (running/paused) — tudo bloqueado, exceto o timer ──────

  Widget _buildActiveView() {
    final category = _service.category;
    final color = _service.displayColor;
    final total = _service.totalSeconds;
    final remaining = _service.remainingSeconds;
    final progress = total == 0 ? 0.0 : 1 - (remaining / total);
    final isPaused = _service.state == FocusSessionState.paused;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _categorySelector(
          selectedCategory: _service.isCustomCategory ? null : category,
          selectedCustomCard: _service.isCustomCategory
              ? _findCustomCardByName(_service.customLabel)
              : null,
          locked: true,
        ),
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: CircularProgressIndicator(
                    value: progress.clamp(0.0, 1.0).toDouble(),
                    strokeWidth: 10,
                    backgroundColor: HelixColors.surface2,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_formatSeconds(remaining),
                        style: const TextStyle(
                            color: HelixColors.textPrimary,
                            fontSize: 40,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(
                      isPaused ? 'Pausada' : 'Em andamento',
                      style: TextStyle(
                          color: isPaused ? HelixColors.textMuted : color,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'Categoria e duração ficam bloqueadas até o fim da sessão.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: HelixColors.textMuted.withValues(alpha: 0.8),
                fontSize: 12),
          ),
        ),
        const SizedBox(height: 28),
        _lockedDurationBadge(),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: isPaused ? _service.resume : _service.pause,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  isPaused ? 'Continuar' : 'Pausar',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: _cancel,
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                side: const BorderSide(color: HelixColors.danger),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Icon(Icons.close_rounded, color: HelixColors.danger),
            ),
          ],
        ),
      ],
    );
  }

  // ── Concluída — somente leitura, permanentemente ────────────────────────

  Widget _buildCompletedView() {
    final label = _service.lastCompletedLabel;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 40),
        Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: HelixColors.success.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded,
                color: HelixColors.success, size: 48),
          ),
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text('Sessão concluída',
              style: TextStyle(
                  color: HelixColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            '$label · ${_service.lastCompletedMinutes} min',
            style: const TextStyle(color: HelixColors.textMuted),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text('+${_service.lastCompletedXp} XP',
              style: const TextStyle(
                  color: HelixColors.gold, fontWeight: FontWeight.bold, fontSize: 16)),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Esta sessão já foi registrada e não pode mais ser editada.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: HelixColors.textMuted.withValues(alpha: 0.8),
                fontSize: 12),
          ),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _newSession,
            style: ElevatedButton.styleFrom(
              backgroundColor: HelixColors.accent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Nova sessão',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Voltar ao Ops Center',
                style: TextStyle(color: HelixColors.accent)),
          ),
        ),
      ],
    );
  }

  // ── Widgets compartilhados ───────────────────────────────────────────

  CategoryCard? _findCustomCardByName(String? name) {
    if (name == null) return null;
    for (final c in _cardsService.allCards) {
      if (c.name == name) return c;
    }
    return null;
  }

  Widget _lockedDurationBadge() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: HelixColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: HelixColors.textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded,
                color: HelixColors.textMuted, size: 14),
            const SizedBox(width: 6),
            Text(_formatMinutes(_service.durationMinutes),
                style: const TextStyle(color: HelixColors.textMuted, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // ── Lista de Categorias (changelog "Reestruturação dos Cards da Sessão
  // de Foco") ──────────────────────────────────────────────────────────
  //
  // Mostra as 5 categorias fixas + os cards de categoria personalizados
  // (CategoryCardsService), ordenados por uso mais recente, seguidos pelo
  // card fixo "+ Novo Card" (oculto enquanto a sessão está bloqueada).

  Widget _categorySelector({
    required FocusCategory? selectedCategory,
    required CategoryCard? selectedCustomCard,
    required bool locked,
  }) {
    final customCards = _cardsService.orderedCards;
    final total = FocusCategory.values.length +
        customCards.length +
        (locked ? 0 : 1);
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: total,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          if (i < FocusCategory.values.length) {
            final cat = FocusCategory.values[i];
            final isSelected = cat == selectedCategory;
            return _categoryChip(
              icon: cat.icon,
              color: cat.color,
              label: cat.label,
              isSelected: isSelected,
              locked: locked,
              onTap: () => _selectCategory(cat),
            );
          }
          final customIndex = i - FocusCategory.values.length;
          if (customIndex < customCards.length) {
            final card = customCards[customIndex];
            final isSelected = card.id == selectedCustomCard?.id;
            return _categoryChip(
              icon: Icons.bookmark_rounded,
              emoji: card.emoji,
              color: Color(card.colorValue),
              label: card.name,
              isSelected: isSelected,
              locked: locked,
              onTap: () => _selectCustomCard(card),
              onLongPress:
                  locked ? null : () => _openEditCustomCardDialog(card),
              onEdit: () => _openEditCustomCardDialog(card),
            );
          }
          return _newCardChip();
        },
      ),
    );
  }

  Widget _categoryChip({
    required IconData icon,
    required Color color,
    required String label,
    required bool isSelected,
    required bool locked,
    required VoidCallback onTap,
    String? emoji,
    VoidCallback? onLongPress,
    VoidCallback? onEdit,
  }) {
    // Enquanto bloqueada, mostra só a categoria ativa (as demais somem
    // visualmente ficando com opacidade reduzida e sem toque).
    final chip = GestureDetector(
      onTap: locked ? null : onTap,
      onLongPress: locked ? null : onLongPress,
      child: Opacity(
        opacity: locked && !isSelected ? 0.3 : 1,
        child: Container(
          width: 92,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.18)
                : HelixColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? color
                  : HelixColors.textMuted.withValues(alpha: 0.15),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              emoji != null
                  ? Text(emoji, style: const TextStyle(fontSize: 20))
                  : Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected
                      ? HelixColors.textPrimary
                      : HelixColors.textMuted,
                  fontSize: 10.5,
                  fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onEdit == null || locked) return chip;
    // Pequeno botão de edição — toque nele (em vez do card) abre o
    // formulário de edição do card de categoria personalizado.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        chip,
        Positioned(
          top: -4,
          right: -4,
          child: GestureDetector(
            onTap: onEdit,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: HelixColors.surface2,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.edit_rounded,
                  size: 12, color: HelixColors.textMuted),
            ),
          ),
        ),
      ],
    );
  }

  /// Card fixo "+ Novo Card" — abre a criação de uma nova categoria
  /// personalizada (nome + tempo padrão), substituindo o antigo botão
  /// "+ Personalizado".
  Widget _newCardChip() {
    return GestureDetector(
      onTap: _openCreateCustomCardDialog,
      child: Container(
        width: 92,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: HelixColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: HelixColors.textMuted.withValues(alpha: 0.25),
            style: BorderStyle.solid,
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: HelixColors.textMuted, size: 22),
            SizedBox(height: 6),
            Text(
              'Novo Card',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: HelixColors.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Cards de Tempo (changelog "Reestruturação dos Cards da Sessão de
  // Foco", seção 4 — correção) ─────────────────────────────────────────
  //
  // Apenas quatro sugestões rápidas e fixas de duração, sem qualquer
  // opção de personalização — a personalização vive exclusivamente nos
  // cards de categoria, acima.

  static const List<int> _quickDurations = [15, 25, 45, 60];

  Widget _timeQuickPicker() {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _quickDurations.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final minutes = _quickDurations[i];
          final selected = minutes == _pendingDuration;
          return GestureDetector(
            onTap: () => _selectDuration(minutes),
            child: Container(
              width: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? _pendingColor.withValues(alpha: 0.18)
                    : HelixColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? _pendingColor
                      : HelixColors.textMuted.withValues(alpha: 0.15),
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Text(
                _formatMinutes(minutes),
                style: TextStyle(
                  color: selected
                      ? HelixColors.textPrimary
                      : HelixColors.textMuted,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
  }

  static String _formatSeconds(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

/// Resultado do diálogo de criação/edição de card de categoria.
/// [delete] indica que o usuário pediu a exclusão do card (só possível em
/// modo de edição) — os demais campos são ignorados nesse caso.
class _CardFormResult {
  final String name;
  final int minutes;
  final String? emoji;
  final bool delete;
  const _CardFormResult({
    required this.name,
    required this.minutes,
    this.emoji,
  }) : delete = false;
  const _CardFormResult.delete()
      : name = '',
        minutes = 0,
        emoji = null,
        delete = true;
}

/// Emojis disponíveis para identificar visualmente uma categoria
/// personalizada (opcional — ver changelog "Reestruturação dos Cards da
/// Sessão de Foco", seção 1: "(Opcional) Ícone da categoria").
const List<String> _kCategoryEmojiChoices = [
  '📚', '💼', '🚗', '📖', '🧘', '💪', '🎯', '🎨',
  '💻', '🎵', '🧪', '⚽', '🍳', '🌱', '✈️', '📝',
];

/// Diálogo de criação/edição de card de categoria personalizado
/// (changelog "Reestruturação dos Cards da Sessão de Foco", seção 1):
/// nome obrigatório + tempo padrão (horas 0–12, minutos 0–59, validado
/// entre 5 min e 12h) + emoji opcional, usando o mesmo seletor de tempo
/// já existente no app. Quando [existing] é informado, o diálogo abre em
/// modo de edição, pré-preenchido, com a opção adicional de excluir o
/// card.
class _CategoryCardFormDialog extends StatefulWidget {
  final CategoryCard? existing;
  const _CategoryCardFormDialog({this.existing});

  @override
  State<_CategoryCardFormDialog> createState() =>
      _CategoryCardFormDialogState();
}

class _CategoryCardFormDialogState extends State<_CategoryCardFormDialog> {
  late final _nameController =
      TextEditingController(text: widget.existing?.name ?? '');
  late int _hours = (widget.existing?.minutes ?? 25) ~/ 60;
  late int _minutes = (widget.existing?.minutes ?? 25) % 60;
  late String? _emoji = widget.existing?.emoji;

  bool get _isEditing => widget.existing != null;
  int get _totalMinutes => _hours * 60 + _minutes;
  bool get _isDurationValid => _totalMinutes >= 5 && _totalMinutes <= 12 * 60;
  bool get _isNameValid => _nameController.text.trim().isNotEmpty;
  bool get _isValid => _isDurationValid && _isNameValid;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HelixColors.surface,
        title: const Text('Excluir card?',
            style: TextStyle(color: HelixColors.textPrimary)),
        content: Text(
          'O card "${widget.existing!.name}" será removido permanentemente '
          'e deixará de aparecer na lista de categorias.',
          style: const TextStyle(color: HelixColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar',
                style: TextStyle(color: HelixColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir',
                style: TextStyle(color: HelixColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(const _CardFormResult.delete());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: HelixColors.surface,
      title: Text(_isEditing ? 'Editar categoria' : 'Nova categoria personalizada',
          style: const TextStyle(color: HelixColors.textPrimary)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nome',
                style: TextStyle(color: HelixColors.textMuted, fontSize: 12)),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              maxLength: 30,
              autofocus: !_isEditing,
              style: const TextStyle(color: HelixColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Ex.: Estudo, Projeto Flutter...',
                hintStyle: TextStyle(
                    color: HelixColors.textMuted.withValues(alpha: 0.6)),
                filled: true,
                fillColor: HelixColors.surface2,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            const Text('Emoji (opcional)',
                style: TextStyle(color: HelixColors.textMuted, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _emojiOption(null),
                for (final e in _kCategoryEmojiChoices) _emojiOption(e),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Tempo padrão',
                style: TextStyle(color: HelixColors.textMuted, fontSize: 12)),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _wheelPicker(
                  label: 'horas',
                  value: _hours,
                  max: 12,
                  onChanged: (v) => setState(() => _hours = v),
                ),
                const SizedBox(width: 16),
                const Text(':',
                    style: TextStyle(
                        color: HelixColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 16),
                _wheelPicker(
                  label: 'min',
                  value: _minutes,
                  max: 59,
                  onChanged: (v) => setState(() => _minutes = v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _isDurationValid
                  ? 'Total: ${_FocusScreenState._formatMinutes(_totalMinutes)}'
                  : 'Escolha entre 5 min e 12h.',
              style: TextStyle(
                color: _isDurationValid
                    ? HelixColors.textMuted
                    : HelixColors.danger,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      actionsAlignment:
          _isEditing ? MainAxisAlignment.spaceBetween : MainAxisAlignment.end,
      actions: [
        if (_isEditing)
          TextButton(
            onPressed: _confirmDelete,
            child: const Text('Excluir',
                style: TextStyle(color: HelixColors.danger)),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar',
                  style: TextStyle(color: HelixColors.textMuted)),
            ),
            TextButton(
              onPressed: _isValid
                  ? () => Navigator.of(context).pop(
                        _CardFormResult(
                          name: _nameController.text.trim(),
                          minutes: _totalMinutes,
                          emoji: _emoji,
                        ),
                      )
                  : null,
              child: const Text('Salvar',
                  style: TextStyle(color: HelixColors.accent)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emojiOption(String? emoji) {
    final isSelected = _emoji == emoji;
    return GestureDetector(
      onTap: () => setState(() => _emoji = emoji),
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? HelixColors.accent.withValues(alpha: 0.18)
              : HelixColors.surface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? HelixColors.accent
                : HelixColors.textMuted.withValues(alpha: 0.15),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: emoji != null
            ? Text(emoji, style: const TextStyle(fontSize: 16))
            : const Icon(Icons.block_rounded,
                size: 16, color: HelixColors.textMuted),
      ),
    );
  }

  Widget _wheelPicker({
    required String label,
    required int value,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: HelixColors.surface2,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButton<int>(
            value: value,
            underline: const SizedBox.shrink(),
            dropdownColor: HelixColors.surface2,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            style: const TextStyle(
                color: HelixColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold),
            items: List.generate(
              max + 1,
              (i) => DropdownMenuItem(
                  value: i, child: Text(i.toString().padLeft(2, '0'))),
            ),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(color: HelixColors.textMuted, fontSize: 11)),
      ],
    );
  }
}
