import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  // Two channels: high-priority for expense popups, default for quieter reminders
  static const _expenseChannelId = 'smartmari_expense_alerts';
  static const _expenseChannelName = 'Expense Reminders';
  static const _quietChannelId = 'smartmari_reminders';
  static const _quietChannelName = 'Budget & Savings Reminders';

  // Stable IDs — never reuse for a different notification type
  static const _idMorning = 1; // daily 9 AM  — expense nudge
  static const _idEvening = 2; // daily 8 PM  — expense nudge
  static const _idMonthly = 3; // 1st of month
  static const _idWeekly = 4;  // every Sunday
  static const _idSavings = 5; // 25th of month

  Future<void> initialize() async {
    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      // Request notification permission (Android 13+)
      final granted = await android.requestNotificationsPermission() ?? false;
      // Request exact alarm permission (Android 12+) — needed so notifications
      // fire at the scheduled time even when the phone is in Doze mode.
      await android.requestExactAlarmsPermission();
      return granted;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(
                alert: true,
                badge: true,
                sound: true,
              ) ??
          false;
    }
    return false;
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Call this whenever notification settings change.
  /// [morningHour]/[morningMinute] and [eveningHour]/[eveningMinute] control
  /// when the daily expense popup reminders fire (24-hour values).
  Future<void> applySettings({
    required bool budgetAlerts,
    required bool walletAlerts,
    required bool savingsAlerts,
    int morningHour = 9,
    int morningMinute = 0,
    int eveningHour = 20,
    int eveningMinute = 0,
  }) async {
    // ── Expense popup reminders (Budget Alerts toggle) ─────────────────
    if (budgetAlerts) {
      await _scheduleDailyAt(
        id: _idMorning,
        hour: morningHour,
        minute: morningMinute,
        title: 'Morning Budget Check',
        body: 'Good morning! Did you forget to log any expenses yesterday?',
        popup: true,
      );
      await _scheduleDailyAt(
        id: _idEvening,
        hour: eveningHour,
        minute: eveningMinute,
        title: "Don't Forget Your Expenses!",
        body: "Take 30 seconds to log today's spending before you go to bed.",
        popup: true,
      );
    } else {
      await _plugin.cancel(_idMorning);
      await _plugin.cancel(_idEvening);
    }

    // ── Monthly reset reminder (Budget Alerts toggle) ───────────────────
    if (budgetAlerts) {
      await _scheduleMonthlyAt(
        id: _idMonthly,
        day: 1,
        hour: 9,
        minute: 0,
        title: 'New Month, Fresh Budget!',
        body:
            "Top up your wallets, review last month's spending and set your savings goal.",
      );
    } else {
      await _plugin.cancel(_idMonthly);
    }

    // ── Weekly spending review (Low Wallet Alerts toggle) ───────────────
    if (walletAlerts) {
      await _scheduleWeeklyAt(
        id: _idWeekly,
        weekday: DateTime.sunday,
        hour: 19,
        minute: 0,
        title: 'Weekly Spending Review',
        body: 'How did your spending look this week? Open SmartMari to check.',
      );
    } else {
      await _plugin.cancel(_idWeekly);
    }

    // ── Savings goal check on the 25th (Savings Alerts toggle) ─────────
    if (savingsAlerts) {
      await _scheduleMonthlyAt(
        id: _idSavings,
        day: 25,
        hour: 19,
        minute: 0,
        title: 'Savings Goal Check',
        body:
            '5 days until month end — are you on track to meet your savings goal?',
      );
    } else {
      await _plugin.cancel(_idSavings);
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  /// Shows an immediate heads-up notification — used for the first-time welcome.
  Future<void> showWelcomeNotification() async {
    await _plugin.show(
      99,
      'Welcome to SmartMari! 🎉',
      'Your finance journey starts now. Add your first wallet and start tracking.',
      _popupDetails,
    );
  }

  // ── Notification detail builders ───────────────────────────────────────

  /// High-importance details → shows as a popup banner on screen.
  NotificationDetails get _popupDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _expenseChannelId,
          _expenseChannelName,
          channelDescription: 'Pop-up reminders to log daily expenses',
          importance: Importance.high,
          priority: Priority.high,
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  /// Default-importance details → appears in the notification drawer quietly.
  NotificationDetails get _quietDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _quietChannelId,
          _quietChannelName,
          channelDescription: 'Monthly and weekly budget reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      );

  // ── Scheduling helpers ─────────────────────────────────────────────────

  Future<void> _scheduleDailyAt({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    bool popup = false,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      popup ? _popupDetails : _quietDetails,
      androidScheduleMode: await _scheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> _scheduleWeeklyAt({
    required int id,
    required int weekday,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (scheduled.weekday != weekday || scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _quietDetails,
      androidScheduleMode: await _scheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> _scheduleMonthlyAt({
    required int id,
    required int day,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, day, hour, minute);
    if (scheduled.isBefore(now)) {
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      scheduled =
          tz.TZDateTime(tz.local, nextYear, nextMonth, day, hour, minute);
    }
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _quietDetails,
      androidScheduleMode: await _scheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
    );
  }
}
