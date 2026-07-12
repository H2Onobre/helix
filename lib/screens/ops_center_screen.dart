import 'package:flutter/material.dart';
import '../services/focus_session_service.dart';
import '../services/storage_service.dart';
import '../theme/helix_theme.dart';
import 'focus_screen.dart';

/// Dashboard principal (aba 1): XP, nível, streak, shield e atalho para
/// iniciar uma sessão de foco (seção 2.2, 4.3, 5 do doc.txt).
class OpsCenterScreen extends StatefulWidget {
  const OpsCenterScreen({super.key});

  @override
  State<OpsCenterScreen> createState() => _OpsCenterScreenState();
}

class _OpsCenterScreenState extends State<OpsCenterScreen> {
  bool _loading = true;
  int _xp = 0;
  int _level = 1;
  int _xpProximoNivel = 100;
  int _streak = 0;
  bool _shield = false;
  int _totalSessions = 0;
  int _totalMinutes = 0;

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    setState(() => _loading = true);

    // Valida streak/shield ao abrir o app (seção 5.2).
    final shieldConsumed = await StorageService.checkStreakOnAppOpen();

    final xp = await StorageService.loadNexusXp();
    final level = await StorageService.loadNexusLevel();
    final xpProximo = await StorageService.loadNexusXpProximo();
    final streak = await StorageService.loadStreakCount();
    final shield = await StorageService.loadShieldAtivo();
    final sessions = await StorageService.loadTotalSessions();
    final minutes = await StorageService.loadTotalMinutes();

    if (!mounted) return;
    setState(() {
      _xp = xp;
      _level = level;
      _xpProximoNivel = xpProximo;
      _streak = streak;
      _shield = shield;
      _totalSessions = sessions;
      _totalMinutes = minutes;
      _loading = false;
    });

    if (shieldConsumed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: HelixColors.surface2,
          content: Text(
            '🛡️ Seu shield absorveu uma falta — streak mantido!',
            style: TextStyle(color: Color(0xFFFFA726)),
          ),
        ),
      );
    }
  }

  Future<void> _abrirFoco() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FocusScreen()),
    );
    await _carregarDados();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: HelixColors.bg,
        body: Center(
            child: CircularProgressIndicator(color: HelixColors.accent)),
      );
    }

    final double progress = _xpProximoNivel == 0
        ? 0.0
        : (_xp / _xpProximoNivel).clamp(0.0, 1.0).toDouble();
    final sColor = streakColor(_streak);

    return Scaffold(
      backgroundColor: HelixColors.bg,
      appBar: AppBar(
        backgroundColor: HelixColors.bg,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HELIX',
                style: TextStyle(
                    color: HelixColors.gold,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2)),
            Text('Ops Center',
                style: TextStyle(
                    color: HelixColors.textPrimary,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _carregarDados,
        color: HelixColors.accent,
        backgroundColor: HelixColors.surface,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _levelCard(progress),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _streakCard(sColor)),
                const SizedBox(width: 12),
                Expanded(child: _statsCard()),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _abrirFoco,
              icon: const Icon(Icons.timer_rounded, color: Colors.white),
              label: Text(
                FocusSessionService.instance.isActive
                    ? 'Ver sessão em andamento'
                    : 'Iniciar Sessão de Foco',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: HelixColors.accent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelCard(double progress) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HelixColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HelixColors.gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Nível $_level — ${levelTitle(_level)}',
                  style: const TextStyle(
                      color: HelixColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const Icon(Icons.military_tech_rounded,
                  color: HelixColors.gold, size: 22),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: HelixColors.surface2,
              valueColor: const AlwaysStoppedAnimation(HelixColors.gold),
            ),
          ),
          const SizedBox(height: 6),
          Text('$_xp / $_xpProximoNivel XP para o próximo nível',
              style: const TextStyle(
                  color: HelixColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _streakCard(Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HelixColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 6),
              if (_shield)
                const Icon(Icons.shield_rounded,
                    color: Color(0xFFFFA726), size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text('$_streak dias',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 20)),
          const SizedBox(height: 2),
          const Text('Streak atual',
              style: TextStyle(color: HelixColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _statsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HelixColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HelixColors.textMuted.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$_totalSessions',
              style: const TextStyle(
                  color: HelixColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 20)),
          const Text('sessões concluídas',
              style: TextStyle(color: HelixColors.textMuted, fontSize: 12)),
          const SizedBox(height: 6),
          Text('$_totalMinutes min totais',
              style: const TextStyle(
                  color: HelixColors.textMuted, fontSize: 11)),
        ],
      ),
    );
  }
}
