import 'package:flutter/material.dart';
import 'screens/finance/finance_screen.dart';
import 'screens/focus_screen.dart';
import 'screens/missions_screen.dart';
import 'screens/ops_center_screen.dart';
import 'screens/profile_screen.dart';
import 'services/category_cards_service.dart';
import 'services/focus_session_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'theme/helix_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Entry point
//
// Substitui o main.dart temporário (que só exibia a FinanceScreen isolada).
// HelixShell agora reúne as 4 abas principais em uma IndexedStack + bottom
// nav, conforme descrito em doc/doc.txt (seção 2.2) e doc/INTEGRACAO_FINANCE.md:
//   • Adiciona a aba "FINANÇAS"
//   • _onFinanceXpEarned repassa XP do módulo financeiro ao StorageService
//     principal (nexus_xp / nexus_level)
// ─────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.init();
  } catch (_) {
    // Algumas plataformas/targets podem não ter suporte completo — não
    // deve impedir o app de iniciar.
  }
  try {
    // Restaura uma sessão de foco em andamento (ex.: app foi minimizado ou
    // morto pelo sistema operacional) — ver
    // doc/Melhorias_Sessao_Foco_HELIX_Atualizado.md, seção 2.
    await FocusSessionService.instance.restore();
  } catch (_) {
    // Nunca deve impedir o app de iniciar.
  }
  try {
    // Carrega os Cards de Categoria personalizados persistidos — ver
    // changelog "Reestruturação dos Cards da Sessão de Foco".
    await CategoryCardsService.instance.restore();
  } catch (_) {
    // Nunca deve impedir o app de iniciar.
  }
  runApp(const HelixApp());
}

class HelixApp extends StatelessWidget {
  const HelixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HELIX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: HelixColors.bg,
        colorScheme: ThemeData.dark().colorScheme.copyWith(
              primary: HelixColors.accent,
              surface: HelixColors.surface,
            ),
      ),
      home: const HelixShell(),
    );
  }
}

/// Container com bottom nav bar e IndexedStack (seção 2.2 do doc.txt).
/// A FocusScreen NÃO é uma aba — ela é empurrada sobre o OpsCenter via
/// Navigator.push (ver OpsCenterScreen._abrirFoco).
class HelixShell extends StatefulWidget {
  const HelixShell({super.key});

  @override
  State<HelixShell> createState() => _HelixShellState();
}

class _HelixShellState extends State<HelixShell> {
  int _index = 0;
  final _focusService = FocusSessionService.instance;

  @override
  void initState() {
    super.initState();
    // O indicador global precisa se redesenhar a cada segundo enquanto a
    // sessão está ativa (seção 4 do
    // doc/Melhorias_Sessao_Foco_HELIX_Atualizado.md).
    _focusService.addListener(_onFocusServiceChanged);
  }

  @override
  void dispose() {
    _focusService.removeListener(_onFocusServiceChanged);
    super.dispose();
  }

  void _onFocusServiceChanged() {
    if (mounted) setState(() {});
  }

  void _onFinanceXpEarned(int xp) {
    // Repassa XP do módulo financeiro ao StorageService principal (mesmo
    // padrão documentado em doc/INTEGRACAO_FINANCE.md).
    StorageService.gainNexusXp(xp);
  }

  Future<void> _openFocusScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FocusScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      const OpsCenterScreen(),
      const MissionsScreen(),
      FinanceScreen(onFinanceXpEarned: _onFinanceXpEarned),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_focusService.isActive) _buildFocusIndicator(),
            Expanded(child: IndexedStack(index: _index, children: screens)),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: HelixColors.surface,
        indicatorColor: HelixColors.accent.withValues(alpha: 0.2),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_rounded, color: HelixColors.textMuted),
            selectedIcon: Icon(Icons.dashboard_rounded, color: HelixColors.accent),
            label: 'Ops Center',
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_rounded, color: HelixColors.textMuted),
            selectedIcon: Icon(Icons.flag_rounded, color: HelixColors.accent),
            label: 'Missões',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_rounded,
                color: HelixColors.textMuted),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded,
                color: HelixColors.accent),
            label: 'Finanças',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded, color: HelixColors.textMuted),
            selectedIcon: Icon(Icons.person_rounded, color: HelixColors.accent),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }

  /// Indicador fixo "🧠 Sessão em andamento / 18:42 restantes" (seção 4).
  /// Toca para voltar direto à FocusScreen, de qualquer aba.
  Widget _buildFocusIndicator() {
    final remaining = _focusService.remainingSeconds;
    final m = (remaining ~/ 60).toString().padLeft(2, '0');
    final s = (remaining % 60).toString().padLeft(2, '0');
    final isPaused = _focusService.state == FocusSessionState.paused;
    final color = _focusService.displayColor;

    return InkWell(
      onTap: _openFocusScreen,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: color.withValues(alpha: 0.15),
        child: Row(
          children: [
            Text(isPaused ? '⏸️' : '🧠', style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isPaused ? 'Sessão pausada' : 'Sessão em andamento',
                    style: const TextStyle(
                        color: HelixColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                  Text(
                    '$m:$s restantes · ${_focusService.displayLabel}',
                    style: TextStyle(
                        color: HelixColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    );
  }
}

