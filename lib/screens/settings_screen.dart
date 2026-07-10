import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:smartmari/services/notification_service.dart';

const _kCurrencies = [
  {'symbol': '\$', 'code': 'USD', 'name': 'US Dollar'},
  {'symbol': 'R', 'code': 'ZAR', 'name': 'South African Rand'},
  {'symbol': 'Z\$', 'code': 'ZWL', 'name': 'Zimbabwean Dollar'},
  {'symbol': '£', 'code': 'GBP', 'name': 'British Pound'},
  {'symbol': '€', 'code': 'EUR', 'name': 'Euro'},
  {'symbol': 'KSh', 'code': 'KES', 'name': 'Kenyan Shilling'},
  {'symbol': '₦', 'code': 'NGN', 'name': 'Nigerian Naira'},
  {'symbol': 'P', 'code': 'BWP', 'name': 'Botswana Pula'},
];

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;

  String _currencySymbol = '\$';
  String _currencyCode = 'USD';
  bool _budgetAlerts = true;
  bool _lowWalletAlerts = true;
  bool _savingsAlerts = true;
  int _morningHour = 9;
  int _morningMinute = 0;
  int _eveningHour = 20;
  int _eveningMinute = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (_user == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_user.uid)
        .get();
    if (!doc.exists) {
      setState(() => _loading = false);
      // No settings doc yet (new user) — apply the in-memory defaults so
      // notifications are scheduled without requiring a settings visit first.
      await _applyNotifications();
      return;
    }
    final settings = (doc.data()?['settings'] as Map<String, dynamic>?) ?? {};
    setState(() {
      _currencySymbol = (settings['currency_symbol'] as String?) ?? '\$';
      _currencyCode = (settings['currency_code'] as String?) ?? 'USD';
      _budgetAlerts = (settings['budget_alerts'] as bool?) ?? true;
      _lowWalletAlerts = (settings['low_wallet_alerts'] as bool?) ?? true;
      _savingsAlerts = (settings['savings_alerts'] as bool?) ?? true;
      _morningHour = (settings['morning_hour'] as int?) ?? 9;
      _morningMinute = (settings['morning_minute'] as int?) ?? 0;
      _eveningHour = (settings['evening_hour'] as int?) ?? 20;
      _eveningMinute = (settings['evening_minute'] as int?) ?? 0;
      _loading = false;
    });
    await NotificationService.instance.applySettings(
      budgetAlerts: _budgetAlerts,
      walletAlerts: _lowWalletAlerts,
      savingsAlerts: _savingsAlerts,
      morningHour: _morningHour,
      morningMinute: _morningMinute,
      eveningHour: _eveningHour,
      eveningMinute: _eveningMinute,
    );
  }

  Future<void> _save() async {
    if (_user == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(_user.uid)
        .set({
      'settings': {
        'currency_symbol': _currencySymbol,
        'currency_code': _currencyCode,
        'budget_alerts': _budgetAlerts,
        'low_wallet_alerts': _lowWalletAlerts,
        'savings_alerts': _savingsAlerts,
        'morning_hour': _morningHour,
        'morning_minute': _morningMinute,
        'evening_hour': _eveningHour,
        'evening_minute': _eveningMinute,
      }
    }, SetOptions(merge: true));
  }

  Future<void> _onToggle(String field, bool value) async {
    setState(() {
      if (field == 'budget') _budgetAlerts = value;
      if (field == 'wallet') _lowWalletAlerts = value;
      if (field == 'savings') _savingsAlerts = value;
    });
    await _save();
    if (value) await NotificationService.instance.requestPermission();
    await _applyNotifications();
  }

  Future<void> _applyNotifications() =>
      NotificationService.instance.applySettings(
        budgetAlerts: _budgetAlerts,
        walletAlerts: _lowWalletAlerts,
        savingsAlerts: _savingsAlerts,
        morningHour: _morningHour,
        morningMinute: _morningMinute,
        eveningHour: _eveningHour,
        eveningMinute: _eveningMinute,
      );

  Future<void> _pickReminderTime({required bool isMorning}) async {
    final initial = TimeOfDay(
      hour: isMorning ? _morningHour : _eveningHour,
      minute: isMorning ? _morningMinute : _eveningMinute,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      if (isMorning) {
        _morningHour = picked.hour;
        _morningMinute = picked.minute;
      } else {
        _eveningHour = picked.hour;
        _eveningMinute = picked.minute;
      }
    });
    await _save();
    await _applyNotifications();
  }

  String _fmtTime(int hour, int minute) {
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $period';
  }

  void _pickCurrency() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Select Currency',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _kCurrencies.length,
              itemBuilder: (ctx, i) {
                final c = _kCurrencies[i];
                final selected = c['code'] == _currencyCode;
                return ListTile(
                  leading: Container(
                    width: 40,
                    alignment: Alignment.center,
                    child: Text(c['symbol']!,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.black87)),
                  ),
                  title: Text(c['name']!),
                  subtitle: Text(c['code']!),
                  trailing: selected
                      ? Icon(Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () {
                    setState(() {
                      _currencySymbol = c['symbol']!;
                      _currencyCode = c['code']!;
                    });
                    _save();
                    Navigator.of(ctx).pop();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF6F7FB),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── PREFERENCES ──────────────────────────────
                _SectionHeader('Preferences'),
                _SettingsCard(children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.currency_exchange, primary),
                    title: const Text('Currency',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('$_currencySymbol  ·  $_currencyCode'),
                    trailing: Icon(Icons.chevron_right,
                        color: Colors.grey.shade400),
                    onTap: _pickCurrency,
                  ),
                ]),

                const SizedBox(height: 20),

                // ── NOTIFICATIONS ─────────────────────────────
                _SectionHeader('Notifications'),
                _SettingsCard(children: [
                  SwitchListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    secondary: _IconBadge(Icons.pie_chart_outline, primary),
                    title: const Text('Budget Alerts',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Daily popup reminders to log your expenses'),
                    value: _budgetAlerts,
                    activeThumbColor: primary,
                    onChanged: (v) => _onToggle('budget', v),
                  ),
                  // Time pickers — shown whenever Budget Alerts is enabled
                  if (_budgetAlerts) ...[
                    const _Divider(),
                    ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      leading: _IconBadge(Icons.wb_sunny_outlined, Colors.orange),
                      title: const Text('Morning Reminder',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(_fmtTime(_morningHour, _morningMinute)),
                      trailing: Icon(Icons.chevron_right,
                          color: Colors.grey.shade400),
                      onTap: () => _pickReminderTime(isMorning: true),
                    ),
                    const _Divider(),
                    ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      leading: _IconBadge(Icons.nights_stay_outlined, Colors.indigo),
                      title: const Text('Evening Reminder',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(_fmtTime(_eveningHour, _eveningMinute)),
                      trailing: Icon(Icons.chevron_right,
                          color: Colors.grey.shade400),
                      onTap: () => _pickReminderTime(isMorning: false),
                    ),
                  ],
                  const _Divider(),
                  SwitchListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    secondary: _IconBadge(
                        Icons.account_balance_wallet_outlined, primary),
                    title: const Text('Low Wallet Warnings',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Alert when a wallet balance drops below \$20'),
                    value: _lowWalletAlerts,
                    activeThumbColor: primary,
                    onChanged: (v) => _onToggle('wallet', v),
                  ),
                  const _Divider(),
                  SwitchListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    secondary: _IconBadge(Icons.savings_outlined, primary),
                    title: const Text('Savings Goal Updates',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Notify when savings goal is met or at risk'),
                    value: _savingsAlerts,
                    activeThumbColor: primary,
                    onChanged: (v) => _onToggle('savings', v),
                  ),
                ]),

                const SizedBox(height: 20),

                // ── PRIVACY & DATA ────────────────────────────
                _SectionHeader('Privacy & Data'),
                _SettingsCard(children: [
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.lock_outline, Colors.blue),
                    title: const Text('Data Storage',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'All your data is stored securely in Google Firebase. '
                        'No data is sold or shared with third parties.'),
                    isThreeLine: true,
                  ),
                  const _Divider(),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.shield_outlined, Colors.blue),
                    title: const Text('Crash Reporting',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Anonymous crash reports are sent to Firebase '
                        'Crashlytics to help improve the app.'),
                    isThreeLine: true,
                  ),
                ]),

                const SizedBox(height: 20),

                // ── ABOUT ─────────────────────────────────────
                _SectionHeader('About'),
                _SettingsCard(children: [
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.info_outline, Colors.grey),
                    title: const Text('Version',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Text('1.0.0',
                        style: TextStyle(color: Colors.grey.shade500)),
                  ),
                  const _Divider(),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.person_outline, Colors.grey),
                    title: const Text('Developer',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Pius Tafadzwa Nyika'),
                  ),
                  const _Divider(),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    leading: _IconBadge(Icons.email_outlined, Colors.grey),
                    title: const Text('Support',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('support@smartmari.app'),
                  ),
                ]),

                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

// ── Helper widgets ───────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Colors.grey.shade500)),
      );
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(children: children),
      );
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, indent: 68, endIndent: 16);
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBadge(this.icon, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 20),
      );
}
