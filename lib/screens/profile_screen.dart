import 'package:flutter/material.dart';
import '../services/finance_storage_service.dart';
import '../services/storage_service.dart';
import '../theme/helix_theme.dart';

class Achievement {
  final String id;
  final String title;
  final String description;
  final bool unlocked;

  Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.unlocked,
  });
}

/// Perfil, conquistas e histórico em tabs (seção 2.2 / 7 do doc.txt).
/// Conquistas são calculadas em tempo real (não persistidas) a partir dos
/// dados já existentes no storage — buildAchievements().
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

const _kAllCategories = FocusCategory.values;

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;

  int _totalXp = 0;
  int _totalMinutes = 0;
  int _streak = 0;
  List<SessionRecord> _history = [];
  List<Achievement> _achievements = [];
  List<Achievement> _financeAchievements = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    try {
      final totalXp = await StorageService.loadTotalXp();
      final totalMinutes = await StorageService.loadTotalMinutes();
      final streak = await StorageService.loadStreakCount();
      final history = await StorageService.loadSessionHistory();

      final categorySessions = <FocusCategory, int>{};
      for (final cat in _kAllCategories) {
        categorySessions[cat] =
            await StorageService.sessionsForCategory(cat.storageKey);
      }
      final concursoSessions =
          categorySessions[FocusCategory.concurso] ?? 0;
      final allCategoriesUsed =
          categorySessions.values.every((count) => count > 0);

      final achievements = _buildAchievements(
        totalXp: totalXp,
        totalMinutes: totalMinutes,
        streak: streak,
        concursoSessions: concursoSessions,
        allCategoriesUsed: allCategoriesUsed,
      );

      final financeAchievements =
          (await FinanceStorageService.loadAchievements())
              .map((a) => Achievement(
                    id: a.id,
                    title: a.title,
                    description: a.description,
                    unlocked: a.unlocked,
                  ))
              .toList();

      if (!mounted) return;
      setState(() {
        _totalXp = totalXp;
        _totalMinutes = totalMinutes;
        _streak = streak;
        _history = history;
        _achievements = achievements;
        _financeAchievements = financeAchievements;
        _loading = false;
      });
    } catch (_) {
      // Defesa em profundidade: mesmo que uma leitura futura falhe por
      // dado corrompido, a tela não deve ficar presa no spinner. A causa
      // raiz (entradas corrompidas de sessão) já é tratada em
      // StorageService.loadSessionHistory().
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  /// buildAchievements() (seção 7 do doc.txt).
  List<Achievement> _buildAchievements({
    required int totalXp,
    required int totalMinutes,
    required int streak,
    required int concursoSessions,
    required bool allCategoriesUsed,
  }) {
    return [
      Achievement(
          id: 'first_focus',
          title: 'Primeiro Foco',
          description: 'Ganhe seu primeiro XP',
          unlocked: totalXp >= 1),
      Achievement(
          id: 'xp_100',
          title: 'Centurião',
          description: 'Acumule 100 XP',
          unlocked: totalXp >= 100),
      Achievement(
          id: 'xp_500',
          title: 'Veterano',
          description: 'Acumule 500 XP',
          unlocked: totalXp >= 500),
      Achievement(
          id: 'xp_1000',
          title: 'Elite',
          description: 'Acumule 1000 XP',
          unlocked: totalXp >= 1000),
      Achievement(
          id: 'streak_3',
          title: 'Momentum',
          description: 'Streak de 3 dias',
          unlocked: streak >= 3),
      Achievement(
          id: 'streak_7',
          title: 'Inabalável',
          description: 'Streak de 7 dias',
          unlocked: streak >= 7),
      Achievement(
          id: 'minutes_60',
          title: 'Hora Sólida',
          description: '60 minutos de foco acumulados',
          unlocked: totalMinutes >= 60),
      Achievement(
          id: 'minutes_300',
          title: 'Operador',
          description: '300 minutos de foco acumulados',
          unlocked: totalMinutes >= 300),
      Achievement(
          id: 'concurso_master',
          title: 'Candidato',
          description: '10 sessões de Concurso Público',
          unlocked: concursoSessions >= 10),
      Achievement(
          id: 'all_categories',
          title: 'Multitarefa',
          description: 'Use todas as 5 categorias de foco',
          unlocked: allCategoriesUsed),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HelixColors.bg,
      appBar: AppBar(
        backgroundColor: HelixColors.bg,
        elevation: 0,
        title: const Text('Perfil',
            style: TextStyle(
                color: HelixColors.textPrimary, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: HelixColors.accent,
          labelColor: HelixColors.accent,
          unselectedLabelColor: HelixColors.textMuted,
          tabs: const [
            Tab(text: 'Conquistas'),
            Tab(text: 'Histórico'),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: HelixColors.accent))
          : Column(
              children: [
                _statsHeader(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _achievementsTab(),
                      _historyTab(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _statsHeader() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HelixColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HelixColors.textMuted.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _stat('$_totalXp', 'XP total'),
          _stat('$_totalMinutes', 'minutos'),
          _stat('$_streak', 'streak'),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: HelixColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 18)),
          Text(label,
              style: const TextStyle(color: HelixColors.textMuted, fontSize: 11)),
        ],
      );

  Widget _achievementsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        const Text('Núcleo',
            style: TextStyle(
                color: HelixColors.textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.8)),
        const SizedBox(height: 8),
        ..._achievements.map(_achievementTile),
        const SizedBox(height: 20),
        const Text('Finanças',
            style: TextStyle(
                color: HelixColors.textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.8)),
        const SizedBox(height: 8),
        ..._financeAchievements.map(_achievementTile),
      ],
    );
  }

  Widget _achievementTile(Achievement a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: a.unlocked
            ? HelixColors.gold.withValues(alpha: 0.08)
            : HelixColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: a.unlocked
              ? HelixColors.gold.withValues(alpha: 0.3)
              : HelixColors.textMuted.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Icon(
            a.unlocked ? Icons.emoji_events_rounded : Icons.lock_outline_rounded,
            color: a.unlocked ? HelixColors.gold : HelixColors.textDim,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title,
                    style: TextStyle(
                        color: a.unlocked
                            ? HelixColors.textPrimary
                            : HelixColors.textMuted,
                        fontWeight: FontWeight.bold)),
                Text(a.description,
                    style: const TextStyle(
                        color: HelixColors.textMuted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyTab() {
    if (_history.isEmpty) {
      return const Center(
        child: Text('Nenhuma sessão registrada ainda.',
            style: TextStyle(color: HelixColors.textMuted)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _history.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final record = _history[i];
        final cat = _kAllCategories.firstWhere(
          (c) => c.storageKey == record.category,
          orElse: () => FocusCategory.trabalho,
        );
        final isKnownCategory = cat.storageKey == record.category;
        // Sessões registradas a partir de um card de categoria
        // personalizado (changelog "Reestruturação dos Cards da Sessão de
        // Foco") não correspondem a nenhuma FocusCategory fixa — nesse
        // caso, exibimos o nome do card diretamente em vez do rótulo da
        // categoria de fallback.
        final displayLabel =
            isKnownCategory ? cat.label : record.category.replaceAll('_', ' ');
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: HelixColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HelixColors.textMuted.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              Icon(cat.icon, color: cat.color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayLabel,
                        style: const TextStyle(
                            color: HelixColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                    Text('${record.minutes} min · ${_formatDate(record.date)}',
                        style: const TextStyle(
                            color: HelixColors.textMuted, fontSize: 11)),
                  ],
                ),
              ),
              Text('+${record.xp} XP',
                  style: const TextStyle(
                      color: HelixColors.gold,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
