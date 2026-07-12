import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — NotificationService
//
// Estava presente no zip mas vazio (0 bytes) — ver doc/AUDITORIA_PROJETO.md,
// seção 3. Implementado conforme sugestão da seção 11.2 de doc/doc.txt:
// "Notificações locais — lembrete diário de foco e alerta de streak em
// risco (flutter_local_notifications)".
//
// Observação: o agendamento recorrente exato por horário do dia (ex.: todo
// dia às 20h) requer o pacote `timezone` (zonedSchedule). Para manter este
// serviço funcional sem adicionar essa dependência nova, o lembrete diário
// aqui é agendado como um atraso relativo (periodicallyShow), e o alerta de
// streak em risco é disparado sob demanda pelo próprio app (ex.: ao detectar
// que o usuário não fez sessão hoje e o dia está avançado). Se quiser
// horário fixo (ex.: sempre 20h), adicionar `timezone: ^0.9.4` ao
// pubspec.yaml e trocar `periodicallyShow` por `zonedSchedule`.
// ─────────────────────────────────────────────────────────────────────────────

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _dailyReminderId = 1001;
  static const int _streakRiskId = 1002;
  static const int _sessionCompleteId = 1003;

  static bool _initialized = false;

  /// Inicializa o plugin. Chamar uma vez no main(), antes de runApp(),
  /// envolto em try/catch pelo chamador — alguns targets de
  /// desktop/web podem não ter suporte completo.
  static Future<void> init() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings);
    _initialized = true;
  }

  /// Solicita permissão de notificação (Android 13+ e iOS).
  static Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    'helix_reminders',
    'Lembretes HELIX',
    channelDescription:
        'Lembretes diários de foco e alertas de streak em risco',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const NotificationDetails _details = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
  );

  /// Agenda um lembrete diário de foco, repetindo a cada 24h a partir de
  /// agora (aproximação sem timezone — ver nota no topo do arquivo).
  static Future<void> scheduleDailyReminder() async {
    await _plugin.periodicallyShow(
      _dailyReminderId,
      'HELIX — Hora de focar 🎯',
      'Você ainda não registrou uma sessão de foco hoje.',
      RepeatInterval.daily,
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> cancelDailyReminder() =>
      _plugin.cancel(_dailyReminderId);

  /// Dispara um alerta imediato de streak em risco. O app decide quando
  /// chamar isso (ex.: usuário abriu o app à noite e ainda não fez uma
  /// sessão hoje, com um streak ativo maior que zero).
  static Future<void> showStreakAtRisk(int streak) async {
    await _plugin.show(
      _streakRiskId,
      '🔥 Streak em risco!',
      'Você está com $streak dias seguidos — não deixe zerar hoje.',
      _details,
    );
  }

  /// Notificação local ao concluir uma sessão de foco (seção 6 de
  /// doc/Melhorias_Sessao_Foco_HELIX_Atualizado.md). Disparada mesmo com o
  /// app em segundo plano, já que o FocusSessionService calcula o tempo
  /// restante pelo relógio (não depende de um Timer rodando em primeiro
  /// plano) — mas a notificação em si só dispara enquanto o processo do
  /// app está vivo.
  static Future<void> showSessionComplete({
    required String categoryLabel,
    required int minutes,
    required int xp,
  }) async {
    await _plugin.show(
      _sessionCompleteId,
      '✅ Sessão concluída!',
      '$categoryLabel — $minutes min · +$xp XP',
      _details,
    );
  }

  static Future<void> cancelAll() => _plugin.cancelAll();
}
