import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — StorageService
//
// Wrapper único do SharedPreferences para o núcleo do app (XP, nível,
// streak, shield, histórico de sessões). Ver doc/doc.txt, seção 3:
// CRÍTICO — todas as telas leem/escrevem nas mesmas chaves definidas aqui.
// ─────────────────────────────────────────────────────────────────────────────

class SessionRecord {
  final String category;
  final int minutes;
  final int xp;
  final DateTime date;

  SessionRecord({
    required this.category,
    required this.minutes,
    required this.xp,
    required this.date,
  });

  factory SessionRecord.fromJson(Map<String, dynamic> json) => SessionRecord(
        category: json['category'] as String,
        minutes: json['minutes'] as int,
        xp: json['xp'] as int,
        date: DateTime.parse(json['date'] as String),
      );

  Map<String, dynamic> toJson() => {
        'category': category,
        'minutes': minutes,
        'xp': xp,
        'date': date.toIso8601String(),
      };
}

class StorageService {
  // ── Chaves unificadas (seção 3.1) ─────────────────────────────────────────
  static const keyTotalXp = 'total_xp';
  static const keyTotalSessions = 'total_sessions';
  static const keyTotalMinutes = 'total_minutes';
  static const keyStreakCount = 'streak_count';
  static const keyLastFocusDate = 'last_focus_date';
  static const keyNexusXp = 'nexus_xp';
  static const keyNexusLevel = 'nexus_level';
  static const keyNexusXpProximo = 'nexus_xp_proximo';
  static const keyNexusShieldAtivo = 'nexus_shield_ativo';
  static const keySessionHistory = 'session_history';
  static const keyMissionsCompleted = 'missions_completed';

  static String catMinutesKey(String category) => 'cat_minutes_$category';
  static String sessionsKey(String category) => 'sessions_$category';
  static String missionKey(String id) => 'mission_$id';

  static String todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  // ── Leitura básica ────────────────────────────────────────────────────────

  static Future<int> loadTotalXp() async =>
      (await SharedPreferences.getInstance()).getInt(keyTotalXp) ?? 0;

  static Future<int> loadTotalSessions() async =>
      (await SharedPreferences.getInstance()).getInt(keyTotalSessions) ?? 0;

  static Future<int> loadTotalMinutes() async =>
      (await SharedPreferences.getInstance()).getInt(keyTotalMinutes) ?? 0;

  static Future<int> loadStreakCount() async =>
      (await SharedPreferences.getInstance()).getInt(keyStreakCount) ?? 0;

  static Future<String?> loadLastFocusDate() async =>
      (await SharedPreferences.getInstance()).getString(keyLastFocusDate);

  static Future<int> loadNexusXp() async =>
      (await SharedPreferences.getInstance()).getInt(keyNexusXp) ?? 0;

  static Future<int> loadNexusLevel() async =>
      (await SharedPreferences.getInstance()).getInt(keyNexusLevel) ?? 1;

  static Future<int> loadNexusXpProximo() async =>
      (await SharedPreferences.getInstance()).getInt(keyNexusXpProximo) ?? 100;

  static Future<bool> loadShieldAtivo() async =>
      (await SharedPreferences.getInstance())
          .getBool(keyNexusShieldAtivo) ??
      false;

  static Future<int> minutesForCategory(String category) async =>
      (await SharedPreferences.getInstance())
          .getInt(catMinutesKey(category)) ??
      0;

  static Future<int> sessionsForCategory(String category) async =>
      (await SharedPreferences.getInstance())
          .getInt(sessionsKey(category)) ??
      0;

  static Future<int> loadMissionsCompleted() async =>
      (await SharedPreferences.getInstance())
          .getInt(keyMissionsCompleted) ??
      0;

  static Future<List<SessionRecord>> loadSessionHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(keySessionHistory) ?? [];
    return _safeParseSessionList(raw).reversed.toList();
  }

  /// Decodifica cada entrada individualmente, ignorando registros
  /// corrompidos ou de esquema antigo em vez de propagar a exceção
  /// (mesmo padrão usado em FinanceStorageService._safeParseList).
  static List<SessionRecord> _safeParseSessionList(List<String> raw) {
    final result = <SessionRecord>[];
    for (final e in raw) {
      try {
        final decoded = jsonDecode(e);
        if (decoded is Map<String, dynamic>) {
          result.add(SessionRecord.fromJson(decoded));
        }
      } catch (_) {
        // Entrada corrompida ou de esquema antigo — ignora e segue.
      }
    }
    return result;
  }

  /// Registra o resultado de uma sessão de foco concluída (chamado pela
  /// FocusScreen). Atualiza XP total, minutos, sessões, streak, histórico
  /// e os contadores por categoria.
  static Future<void> registerSession({
    required String category,
    required int minutes,
    required int xp,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(keyTotalXp, (prefs.getInt(keyTotalXp) ?? 0) + xp);
    await prefs.setInt(
        keyTotalSessions, (prefs.getInt(keyTotalSessions) ?? 0) + 1);
    await prefs.setInt(
        keyTotalMinutes, (prefs.getInt(keyTotalMinutes) ?? 0) + minutes);
    await prefs.setInt(catMinutesKey(category),
        (prefs.getInt(catMinutesKey(category)) ?? 0) + minutes);
    await prefs.setInt(
        sessionsKey(category), (prefs.getInt(sessionsKey(category)) ?? 0) + 1);

    final history = prefs.getStringList(keySessionHistory) ?? [];
    history.add(jsonEncode(SessionRecord(
      category: category,
      minutes: minutes,
      xp: xp,
      date: DateTime.now(),
    ).toJson()));
    if (history.length > 100) {
      history.removeRange(0, history.length - 100);
    }
    await prefs.setStringList(keySessionHistory, history);

    await _updateStreakOnSessionComplete(prefs);
  }

  /// FocusScreen._atualizarStreak() — incrementa ao concluir sessão,
  /// comparando last_focus_date com ontem/hoje (seção 5.1).
  static Future<void> _updateStreakOnSessionComplete(
      SharedPreferences prefs) async {
    final today = todayKey();
    final last = prefs.getString(keyLastFocusDate);
    var streak = prefs.getInt(keyStreakCount) ?? 0;

    if (last == today) {
      // Já contabilizou hoje; nada a fazer.
      return;
    }

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yesterdayKey = '${yesterday.year.toString().padLeft(4, '0')}-'
        '${yesterday.month.toString().padLeft(2, '0')}-'
        '${yesterday.day.toString().padLeft(2, '0')}';

    if (last == yesterdayKey || last == null) {
      streak += 1;
    } else {
      // Quebrou o streak sem shield disponível para consumir aqui —
      // a validação/consumo de shield acontece na abertura do app
      // (OpsCenterScreen._carregarDados, ver checkStreakOnAppOpen).
      streak = 1;
    }

    await prefs.setInt(keyStreakCount, streak);
    await prefs.setString(keyLastFocusDate, today);

    // Shield ganho a cada 7 dias consecutivos (seção 5.2).
    if (streak > 0 && streak % 7 == 0) {
      await prefs.setBool(keyNexusShieldAtivo, true);
    }
  }

  /// OpsCenterScreen._carregarDados() — valida o streak ao abrir o app.
  /// Se passou mais de 1 dia sem sessão, consome o shield (se houver) para
  /// manter o streak, ou zera o streak caso não haja shield disponível.
  ///
  /// Retorna `true` se um shield foi consumido nesta chamada (para a UI
  /// exibir um aviso), `false` caso contrário.
  static Future<bool> checkStreakOnAppOpen() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getString(keyLastFocusDate);
    if (last == null) return false;

    final lastDate = DateTime.tryParse(last);
    if (lastDate == null) return false;

    final today = DateTime.now();
    final daysSince = DateTime(today.year, today.month, today.day)
        .difference(DateTime(lastDate.year, lastDate.month, lastDate.day))
        .inDays;

    if (daysSince <= 1) return false; // ainda dentro do prazo, nada a fazer

    final hasShield = prefs.getBool(keyNexusShieldAtivo) ?? false;
    if (hasShield && daysSince == 2) {
      // Absorve a falta de 1 dia: streak mantido, shield consumido.
      await prefs.setBool(keyNexusShieldAtivo, false);
      return true;
    }

    // Sem shield ou falta grande demais: zera o streak.
    await prefs.setInt(keyStreakCount, 0);
    return false;
  }

  /// Progressão de nível do OpsCenterScreen (seção 4.3): cresce 50% por
  /// level up, começando em 100 XP.
  static Future<Map<String, int>> gainNexusXp(int amount) async {
    final prefs = await SharedPreferences.getInstance();
    var xp = (prefs.getInt(keyNexusXp) ?? 0) + amount;
    var level = prefs.getInt(keyNexusLevel) ?? 1;
    var xpParaProximoNivel = prefs.getInt(keyNexusXpProximo) ?? 100;

    var leveledUp = false;
    while (xp >= xpParaProximoNivel) {
      xp -= xpParaProximoNivel;
      level += 1;
      xpParaProximoNivel = (xpParaProximoNivel * 1.5).round();
      leveledUp = true;
    }

    await prefs.setInt(keyNexusXp, xp);
    await prefs.setInt(keyNexusLevel, level);
    await prefs.setInt(keyNexusXpProximo, xpParaProximoNivel);

    return {
      'xp': xp,
      'level': level,
      'xpParaProximoNivel': xpParaProximoNivel,
      'leveledUp': leveledUp ? 1 : 0,
    };
  }

  /// Fórmula alternativa usada apenas para exibição no ProfileScreen
  /// (seção 4.3): xpParaNivel(n) = n² * 100. Mantida separada de propósito
  /// — é uma dívida técnica conhecida (seção 11.1) que ainda não foi
  /// unificada com gainNexusXp().
  static int xpParaNivelQuadratico(int n) => n * n * 100;

  static Future<void> incrementMissionsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        keyMissionsCompleted, (prefs.getInt(keyMissionsCompleted) ?? 0) + 1);
  }
}
