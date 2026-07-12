import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import '../theme/helix_theme.dart';

/// Dialog com confete exibido quando uma missão é concluída
/// (MissionsScreen, ao detectar missões novas via didChangeDependencies).
class MissionCompleteOverlay extends StatefulWidget {
  final String missionTitle;
  final int xpReward;

  const MissionCompleteOverlay({
    super.key,
    required this.missionTitle,
    required this.xpReward,
  });

  static Future<void> show(
    BuildContext context, {
    required String missionTitle,
    required int xpReward,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => MissionCompleteOverlay(
        missionTitle: missionTitle,
        xpReward: xpReward,
      ),
    );
  }

  @override
  State<MissionCompleteOverlay> createState() =>
      _MissionCompleteOverlayState();
}

class _MissionCompleteOverlayState extends State<MissionCompleteOverlay>
    with SingleTickerProviderStateMixin {
  late final ConfettiController _confetti;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _confetti.play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirection: pi / 2,
            emissionFrequency: 0.05,
            numberOfParticles: 20,
            maxBlastForce: 20,
            minBlastForce: 8,
            gravity: 0.25,
            colors: const [
              HelixColors.gold,
              HelixColors.accent,
              HelixColors.success,
              HelixColors.purple,
            ],
          ),
        ),
        Center(
          child: ScaleTransition(
            scale: Tween(begin: 0.95, end: 1.05).animate(
              CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
            ),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: HelixColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: HelixColors.gold.withValues(alpha: 0.4), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: HelixColors.gold.withValues(alpha: 0.2),
                    blurRadius: 30,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🏆', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  const Text(
                    'MISSÃO CONCLUÍDA',
                    style: TextStyle(
                      color: HelixColors.gold,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.missionTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: HelixColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '+${widget.xpReward} XP',
                    style: const TextStyle(
                      color: HelixColors.success,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HelixColors.accent,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Continuar',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
