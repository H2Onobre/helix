import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/helix_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — FocusSessionService
//
// Serviço Singleton responsável por TODA a lógica da sessão de foco — ver
// doc/Melhorias_Sessao_Foco_HELIX_Atualizado.md, seções 1-3. Nenhuma tela
// controla o cronômetro diretamente: FocusScreen e o indicador global só
// leem o estado daqui e chamam start()/pause()/resume()/cancel().
//
// O tempo restante é sempre recalculado a partir do relógio
// (tempoConfigurado - (DateTime.now() - horaInicio)), nunca por
// decremento de um Timer — o Timer interno serve apenas para notificar a
// UI para se redesenhar a cada segundo enquanto a sessão está rodando.
// ─────────────────────────────────────────────────────────────────────────────

enum FocusSessionState { notStarted, running, paused, completed }

class FocusSessionService extends ChangeNotifier {
  FocusSessionService._();
  static final FocusSessionService instance = FocusSessionService._();

  static const _keyState = 'focus_session_state';
  static const _keyCategory = 'focus_session_category';
  static const _keyDurationMinutes = 'focus_session_duration_minutes';
  static const _keyStartedAt = 'focus_session_started_at';
  static const _keyElapsedBeforePause = 'focus_session_elapsed_before_pause_ms';
  static const _keyLastCompletedXp = 'focus_session_last_completed_xp';
  static const _keyCustomLabel = 'focus_session_custom_label';
  static const _keyCustomColor = 'focus_session_custom_color';
  static const _keyCustomStorageKey = 'focus_session_custom_storage_key';
  static const _keyCustomEmoji = 'focus_session_custom_emoji';

  Timer? _ticker;

  FocusSessionState state = FocusSessionState.notStarted;
  FocusCategory category = FocusCategory.trabalho;
  int durationMinutes = 25;
  DateTime? _startedAt;
  Duration _elapsedBeforePause = Duration.zero;

  /// Quando a sessão foi configurada a partir de um card de categoria
  /// PERSONALIZADO (ver changelog "Reestruturação dos Cards da Sessão de
  /// Foco"), estes campos sobrepõem o rótulo/cor exibidos e a chave usada
  /// para registrar estatísticas — [category] continua sendo usado
  /// internamente como categoria-base (sem bônus de XP) para fins de
  /// missões, já que estas são definidas apenas para as 5 categorias fixas.
  String? customLabel;
  int? customColorValue;
  String? customStorageKey;
  String? customEmoji;

  bool get isCustomCategory => customLabel != null;

  /// Rótulo exibido na UI — nome da categoria fixa, ou nome do card de
  /// categoria personalizado quando aplicável.
  String get displayLabel => customLabel ?? category.label;

  /// Chave usada para registrar estatísticas (StorageService) — nome do
  /// card personalizado, ou a chave da categoria fixa.
  String get displayStorageKey => customStorageKey ?? category.storageKey;

  /// Cor exibida na UI — cor do card personalizado, ou cor da categoria
  /// fixa.
  Color get displayColor =>
      customColorValue != null ? Color(customColorValue!) : category.color;

  /// Ícone exibido na UI — categorias personalizadas usam sempre um ícone
  /// padrão de "marcador" quando nenhum emoji foi escolhido na criação.
  IconData get displayIcon =>
      isCustomCategory ? Icons.bookmark_rounded : category.icon;

  /// Emoji escolhido para a categoria personalizada, se houver — tem
  /// prioridade sobre [displayIcon] quando não nulo.
  String? get displayEmoji => customEmoji;

  /// XP da última sessão concluída — usado pela tela para mostrar o resumo
  /// final mesmo depois de o serviço já ter sido resetado para uma nova
  /// configuração.
  int lastCompletedXp = 0;
  int lastCompletedMinutes = 0;
  FocusCategory lastCompletedCategory = FocusCategory.trabalho;
  String? lastCompletedCustomLabel;
  int? lastCompletedCustomColorValue;
  String? lastCompletedCustomEmoji;

  /// Rótulo da última sessão concluída, considerando categorias
  /// personalizadas.
  String get lastCompletedLabel =>
      lastCompletedCustomLabel ?? lastCompletedCategory.label;

  /// Cor da última sessão concluída, considerando categorias
  /// personalizadas.
  Color get lastCompletedColor => lastCompletedCustomColorValue != null
      ? Color(lastCompletedCustomColorValue!)
      : lastCompletedCategory.color;

  /// Emoji da última sessão concluída, se aplicável.
  String? get lastCompletedEmoji => lastCompletedCustomEmoji;

  int get totalSeconds => durationMinutes * 60;

  /// Somente pode ser editada (categoria/duração) neste estado — seção 1.
  bool get isEditable => state == FocusSessionState.notStarted;
  bool get isActive =>
      state == FocusSessionState.running || state == FocusSessionState.paused;

  /// Tempo restante calculado pelo relógio, não por decremento de Timer
  /// (seção 2 — "O cálculo não deverá depender exclusivamente de um
  /// Timer").
  int get elapsedSeconds {
    if (state == FocusSessionState.running && _startedAt != null) {
      return _elapsedBeforePause.inSeconds +
          DateTime.now().difference(_startedAt!).inSeconds;
    }
    return _elapsedBeforePause.inSeconds;
  }

  int get remainingSeconds =>
      (totalSeconds - elapsedSeconds).clamp(0, totalSeconds).toInt();

  bool get isTimeUp => isActive && remainingSeconds <= 0;

  // ── Ciclo de vida ──────────────────────────────────────────────────────

  /// Carrega estado persistido (ex.: app reaberto após ser minimizado ou
  /// morto pelo sistema) e os últimos tempos personalizados. Deve ser
  /// chamado uma vez no main(), antes de runApp().
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();

    lastCompletedXp = prefs.getInt(_keyLastCompletedXp) ?? 0;

    final savedState = prefs.getString(_keyState);
    if (savedState != 'running' && savedState != 'paused') return;

    final categoryKey = prefs.getString(_keyCategory);
    final duration = prefs.getInt(_keyDurationMinutes);
    final elapsedBeforePauseMs = prefs.getInt(_keyElapsedBeforePause) ?? 0;
    if (categoryKey == null || duration == null) return;

    category = FocusCategory.values.firstWhere(
      (c) => c.storageKey == categoryKey,
      orElse: () => FocusCategory.trabalho,
    );
    durationMinutes = duration;
    _elapsedBeforePause = Duration(milliseconds: elapsedBeforePauseMs);
    customLabel = prefs.getString(_keyCustomLabel);
    customColorValue = prefs.getInt(_keyCustomColor);
    customStorageKey = prefs.getString(_keyCustomStorageKey);
    customEmoji = prefs.getString(_keyCustomEmoji);

    if (savedState == 'running') {
      final startedAtMillis = prefs.getInt(_keyStartedAt);
      if (startedAtMillis == null) return;
      _startedAt = DateTime.fromMillisecondsSinceEpoch(startedAtMillis);
      state = FocusSessionState.running;
    } else {
      state = FocusSessionState.paused;
    }

    if (remainingSeconds <= 0) {
      // O tempo já teria se esgotado enquanto o app estava fechado. Não
      // finalizamos automaticamente aqui (sem BuildContext/StorageService
      // acoplados) — apenas deixamos isTimeUp==true; a primeira tela que
      // observar o serviço (FocusScreen ou o indicador global) dispara a
      // finalização normalmente.
    }

    if (state == FocusSessionState.running) _startTicker();
    notifyListeners();
  }

  /// Só é permitido configurar categoria/duração enquanto notStarted
  /// (seção 1 — "Não iniciada"). Quando a seleção corrente é um card de
  /// categoria personalizado, [customLabel]/[customColorValue]/
  /// [customStorageKey] devem ser passados para que a sessão exiba e
  /// registre a categoria personalizada corretamente; passe-os como null
  /// (ou simplesmente omita) para uma categoria fixa.
  void configure({
    required FocusCategory category,
    required int durationMinutes,
    String? customLabel,
    int? customColorValue,
    String? customStorageKey,
    String? customEmoji,
  }) {
    if (!isEditable) return;
    this.category = category;
    this.durationMinutes = durationMinutes;
    this.customLabel = customLabel;
    this.customColorValue = customColorValue;
    this.customStorageKey = customStorageKey;
    this.customEmoji = customEmoji;
    notifyListeners();
  }

  Future<void> start() async {
    if (!isEditable) return;
    state = FocusSessionState.running;
    _startedAt = DateTime.now();
    _elapsedBeforePause = Duration.zero;
    await _persist();
    _startTicker();
    notifyListeners();
  }

  Future<void> pause() async {
    if (state != FocusSessionState.running) return;
    _elapsedBeforePause = Duration(seconds: elapsedSeconds);
    _startedAt = null;
    state = FocusSessionState.paused;
    _ticker?.cancel();
    await _persist();
    notifyListeners();
  }

  Future<void> resume() async {
    if (state != FocusSessionState.paused) return;
    _startedAt = DateTime.now();
    state = FocusSessionState.running;
    await _persist();
    _startTicker();
    notifyListeners();
  }

  /// Cancela a sessão em andamento sem registrar XP nem histórico. Volta
  /// diretamente para "Não iniciada" com uma configuração nova — não há
  /// necessidade de manter um estado "cancelada" separado, já que nada foi
  /// gravado (seção 1 — sessões canceladas não entram no histórico).
  Future<void> cancel() async {
    _ticker?.cancel();
    state = FocusSessionState.notStarted;
    _startedAt = null;
    _elapsedBeforePause = Duration.zero;
    await _clearPersisted();
    notifyListeners();
  }

  /// Marca a sessão como concluída e imutável (seção 1 — "Finalizada").
  /// Quem chama isso (FocusScreen) já deve ter gravado XP/histórico via
  /// StorageService/MissionsService antes — este método apenas trava o
  /// estado do cronômetro em si.
  Future<void> finish({required int xpEarned}) async {
    _ticker?.cancel();
    lastCompletedXp = xpEarned;
    lastCompletedMinutes = durationMinutes;
    lastCompletedCategory = category;
    lastCompletedCustomLabel = customLabel;
    lastCompletedCustomColorValue = customColorValue;
    lastCompletedCustomEmoji = customEmoji;
    state = FocusSessionState.completed;
    _startedAt = null;
    _elapsedBeforePause = Duration.zero;
    await _clearPersisted();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastCompletedXp, xpEarned);
    notifyListeners();
  }

  /// Chamado pela FocusScreen depois de mostrar o resumo da sessão
  /// concluída, para liberar uma nova configuração.
  void resetToNotStarted() {
    state = FocusSessionState.notStarted;
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    // O Timer aqui só existe para acordar a UI a cada segundo — o valor
    // exibido sempre vem de remainingSeconds, calculado pelo relógio.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
    });
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyState,
      state == FocusSessionState.running ? 'running' : 'paused',
    );
    await prefs.setString(_keyCategory, category.storageKey);
    await prefs.setInt(_keyDurationMinutes, durationMinutes);
    if (_startedAt != null) {
      await prefs.setInt(_keyStartedAt, _startedAt!.millisecondsSinceEpoch);
    } else {
      await prefs.remove(_keyStartedAt);
    }
    await prefs.setInt(
        _keyElapsedBeforePause, _elapsedBeforePause.inMilliseconds);
    if (customLabel != null) {
      await prefs.setString(_keyCustomLabel, customLabel!);
    } else {
      await prefs.remove(_keyCustomLabel);
    }
    if (customColorValue != null) {
      await prefs.setInt(_keyCustomColor, customColorValue!);
    } else {
      await prefs.remove(_keyCustomColor);
    }
    if (customStorageKey != null) {
      await prefs.setString(_keyCustomStorageKey, customStorageKey!);
    } else {
      await prefs.remove(_keyCustomStorageKey);
    }
    if (customEmoji != null) {
      await prefs.setString(_keyCustomEmoji, customEmoji!);
    } else {
      await prefs.remove(_keyCustomEmoji);
    }
  }

  Future<void> _clearPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyState);
    await prefs.remove(_keyCategory);
    await prefs.remove(_keyDurationMinutes);
    await prefs.remove(_keyStartedAt);
    await prefs.remove(_keyElapsedBeforePause);
    await prefs.remove(_keyCustomLabel);
    await prefs.remove(_keyCustomColor);
    await prefs.remove(_keyCustomStorageKey);
    await prefs.remove(_keyCustomEmoji);
  }
}
