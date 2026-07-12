import 'package:flutter/material.dart';
import '../services/missions_service.dart';
import '../theme/helix_theme.dart';
import 'mission_complete_overlay.dart';

/// Missões semanais (aba 2). Ao entrar na tela, dispara o overlay de
/// confete para qualquer missão recém-concluída ainda não exibida
/// (seção 6.2, passos 3-4 do doc.txt).
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  bool _loading = true;
  List<MissionProgress> _missions = [];

  // Controla quais conclusões já foram exibidas nesta sessão do app,
  // para não repetir o overlay a cada re-entrada na aba.
  final Set<String> _overlayShown = {};

  @override
  void initState() {
    super.initState();
    _loadMissions(checkOverlay: true);
  }

  Future<void> _loadMissions({bool checkOverlay = false}) async {
    final missions = await MissionsService.loadAll();
    if (!mounted) return;

    if (checkOverlay) {
      for (final m in missions) {
        if (m.completed && !_overlayShown.contains(m.id)) {
          _overlayShown.add(m.id);
          // Agenda o overlay para depois do primeiro frame.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            MissionCompleteOverlay.show(
              context,
              missionTitle: m.definition.title,
              xpReward: m.definition.xpReward,
            );
          });
        }
      }
    }

    setState(() {
      _missions = missions;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HelixColors.bg,
      appBar: AppBar(
        backgroundColor: HelixColors.bg,
        elevation: 0,
        title: const Text('Missões Semanais',
            style: TextStyle(
                color: HelixColors.textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: HelixColors.accent))
          : RefreshIndicator(
              onRefresh: () => _loadMissions(),
              color: HelixColors.accent,
              backgroundColor: HelixColors.surface,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _missions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) => _MissionCard(mission: _missions[i]),
              ),
            ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  final MissionProgress mission;

  const _MissionCard({required this.mission});

  @override
  Widget build(BuildContext context) {
    final def = mission.definition;
    final color = mission.completed ? HelixColors.success : def.category.color;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HelixColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(def.category.icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(def.title,
                    style: const TextStyle(
                        color: HelixColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15)),
              ),
              if (mission.completed)
                const Icon(Icons.check_circle_rounded,
                    color: HelixColors.success, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${def.category.label} · ${def.targetMinutes} min',
            style: const TextStyle(color: HelixColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: mission.progress,
              minHeight: 8,
              backgroundColor: HelixColors.surface2,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${mission.progressMinutes} / ${def.targetMinutes} min',
                style: const TextStyle(color: HelixColors.textMuted, fontSize: 11),
              ),
              Text(
                '+${def.xpReward} XP',
                style: const TextStyle(
                    color: HelixColors.gold,
                    fontSize: 11,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
