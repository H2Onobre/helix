import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/helix_theme.dart';
import 'storage_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Sistema de Missões (seção 6 de doc/doc.txt)
// ─────────────────────────────────────────────────────────────────────────────

class MissionDefinition {
  final String id;
  final String title;
  final FocusCategory category;
  final int targetMinutes;
  final int xpReward;

  const MissionDefinition({
    required this.id,
    required this.title,
    required this.category,
    required this.targetMinutes,
    required this.xpReward,
  });
}

/// Missões disponíveis (seção 6.1). Hardcoded — dívida técnica conhecida
/// (seção 11.1): mover para JSON/Firebase se precisar escalar.
const List<MissionDefinition> kMissionDefinitions = [
  MissionDefinition(
    id: 'concurso_daily',
    title: 'Candidato Dedicado',
    category: FocusCategory.concurso,
    targetMinutes: 60,
    xpReward: 150,
  ),
  MissionDefinition(
    id: 'focus_streak',
    title: 'Bloco de Foco',
    category: FocusCategory.trabalho,
    targetMinutes: 25,
    xpReward: 80,
  ),
  MissionDefinition(
    id: 'cnh_teoria',
    title: 'Teoria em Dia',
    category: FocusCategory.cnh,
    targetMinutes: 20,
    xpReward: 60,
  ),
  MissionDefinition(
    id: 'leitura_diaria',
    title: 'Leitor Constante',
    category: FocusCategory.leitura,
    targetMinutes: 15,
    xpReward: 50,
  ),
  MissionDefinition(
    id: 'descanso_estrategico',
    title: 'Mente Afiada',
    category: FocusCategory.descanso,
    targetMinutes: 10,
    xpReward: 30,
  ),
  MissionDefinition(
    id: 'triplo_foco',
    title: 'Operação Tripla',
    category: FocusCategory.trabalho,
    targetMinutes: 75,
    xpReward: 200,
  ),
];

class MissionProgress {
  final String id;
  final int progressMinutes;
  final bool completed;
  final String? completedWeek; // "yyyy-Www"

  MissionProgress({
    required this.id,
    this.progressMinutes = 0,
    this.completed = false,
    this.completedWeek,
  });

  MissionDefinition get definition =>
      kMissionDefinitions.firstWhere((m) => m.id == id);

  double get progress => (progressMinutes / definition.targetMinutes).clamp(0.0, 1.0).toDouble();

  factory MissionProgress.fromJson(Map<String, dynamic> json) =>
      MissionProgress(
        id: json['id'] as String,
        progressMinutes: json['progressMinutes'] as int? ?? 0,
        completed: json['completed'] as bool? ?? false,
        completedWeek: json['completedDate'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'progressMinutes': progressMinutes,
        'completed': completed,
        'completedDate': completedWeek,
      };
}

/// Chave semanal no formato "yyyy-Www" (ISO week), usada para resetar
/// missões automaticamente toda segunda-feira (seção 6.2, passo 5).
String currentWeekKey([DateTime? now]) {
  final date = now ?? DateTime.now();
  // ISO 8601 week number.
  final thursday = date.add(Duration(days: 3 - ((date.weekday + 6) % 7)));
  final firstDayOfYear = DateTime(thursday.year, 1, 1);
  final week =
      ((thursday.difference(firstDayOfYear).inDays) / 7).floor() + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

class MissionsService {
  /// Carrega o progresso de todas as missões, resetando automaticamente
  /// qualquer missão cuja `completedDate` seja de uma semana anterior à
  /// atual (seção 6.2, passo 5).
  static Future<List<MissionProgress>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final week = currentWeekKey();
    final result = <MissionProgress>[];

    for (final def in kMissionDefinitions) {
      final raw = prefs.getString(StorageService.missionKey(def.id));
      if (raw == null) {
        result.add(MissionProgress(id: def.id));
        continue;
      }
      final parsed = MissionProgress.fromJson(jsonDecode(raw));
      if (parsed.completed && parsed.completedWeek != week) {
        // Semana virou: reseta a missão.
        await prefs.remove(StorageService.missionKey(def.id));
        result.add(MissionProgress(id: def.id));
      } else {
        result.add(parsed);
      }
    }
    return result;
  }

  /// Incrementa o progresso das missões cuja categoria bate com a sessão
  /// concluída (FocusScreen._atualizarMissoes(), seção 6.2 passo 1-2).
  /// Retorna as missões recém-completadas nesta chamada.
  static Future<List<MissionProgress>> registerFocusSession({
    required FocusCategory category,
    required int minutes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final week = currentWeekKey();
    final all = await loadAll();
    final newlyCompleted = <MissionProgress>[];

    for (final progress in all) {
      final def = progress.definition;
      if (def.category != category || progress.completed) continue;

      final updatedMinutes = progress.progressMinutes + minutes;
      final completed = updatedMinutes >= def.targetMinutes;
      final updated = MissionProgress(
        id: def.id,
        progressMinutes:
            completed ? def.targetMinutes : updatedMinutes,
        completed: completed,
        completedWeek: completed ? week : null,
      );
      await prefs.setString(
          StorageService.missionKey(def.id), jsonEncode(updated.toJson()));
      if (completed) {
        newlyCompleted.add(updated);
        await StorageService.incrementMissionsCompleted();
      }
    }
    return newlyCompleted;
  }
}
