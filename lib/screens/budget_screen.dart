import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _kCategoryIcons = <String, IconData>{
  'Food & Groceries': Icons.restaurant,
  'Transport': Icons.directions_car,
  'Bills & Utilities': Icons.bolt,
  'Entertainment': Icons.movie,
  'Health & Medical': Icons.local_hospital,
  'Shopping': Icons.shopping_bag,
  'Education': Icons.school,
  'Housing & Rent': Icons.home,
  'Travel': Icons.flight,
  'Personal Care': Icons.spa,
  'Other': Icons.more_horiz,
};

const _kCategoryColors = <String, Color>{
  'Food & Groceries': Color(0xFFFF6B35),
  'Transport': Color(0xFF4361EE),
  'Bills & Utilities': Color(0xFFF72585),
  'Entertainment': Color(0xFF7209B7),
  'Health & Medical': Color(0xFF4CC9F0),
  'Shopping': Color(0xFFFF9F1C),
  'Education': Color(0xFF2EC4B6),
  'Housing & Rent': Color(0xFF3A86FF),
  'Travel': Color(0xFF8338EC),
  'Personal Care': Color(0xFFE63946),
  'Other': Color(0xFF6C757D),
};

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final _user = FirebaseAuth.instance.currentUser;

  late final Stream<DocumentSnapshot> _userStream;
  late final Stream<QuerySnapshot> _walletsStream;
  late final Stream<QuerySnapshot> _txStream;

  @override
  void initState() {
    super.initState();
    if (_user == null) return;
    final uid = _user!.uid;
    final now = DateTime.now();
    final monthStart = Timestamp.fromDate(DateTime(now.year, now.month, 1));

    _userStream = FirebaseFirestore.instance.collection('users').doc(uid).snapshots();

    _walletsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('income_sources')
        .snapshots();

    _txStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .where('created_at', isGreaterThanOrEqualTo: monthStart)
        .snapshots();
  }

  Future<void> _showSavingsGoalDialog(double current, String sym) async {
    final uid = _user?.uid;
    if (uid == null) return;
    final ctrl = TextEditingController(
        text: current > 0 ? current.toStringAsFixed(2) : '');
    String? err;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Monthly Savings Goal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How much do you want to save this month? The rest becomes your spendable budget.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))
                ],
                decoration: InputDecoration(
                  labelText: 'Savings goal',
                  prefixText: '$sym ',
                  errorText: err,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => ss(() => err = null),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final v = double.tryParse(ctrl.text.trim());
                      if (v == null || v < 0) {
                        ss(() => err = 'Enter a valid amount');
                        return;
                      }
                      ss(() => saving = true);
                      final nav = Navigator.of(ctx);
                      try {
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .set({'savings_goal': v}, SetOptions(merge: true));
                        nav.pop();
                      } catch (_) {
                        ss(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
  }

  Future<void> _showCategoryLimitDialog(
      String category, double current, String sym) async {
    final uid = _user?.uid;
    if (uid == null) return;
    final ctrl = TextEditingController(
        text: current > 0 ? current.toStringAsFixed(2) : '');
    String? err;
    bool saving = false;
    final color = _kCategoryColors[category] ?? Colors.grey;
    final icon = _kCategoryIcons[category] ?? Icons.category;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(category,
                    style: const TextStyle(fontSize: 15),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Set a monthly spending limit for this category.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))
                ],
                decoration: InputDecoration(
                  labelText: 'Monthly limit',
                  prefixText: '$sym ',
                  errorText: err,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => ss(() => err = null),
              ),
            ],
          ),
          actions: [
            if (current > 0)
              TextButton(
                onPressed: saving
                    ? null
                    : () async {
                        ss(() => saving = true);
                        final nav = Navigator.of(ctx);
                        try {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(uid)
                              .update({
                            'budget_limits.$category': FieldValue.delete()
                          });
                          nav.pop();
                        } catch (_) {
                          ss(() => saving = false);
                        }
                      },
                child: const Text('Remove',
                    style: TextStyle(color: Colors.red)),
              ),
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final v = double.tryParse(ctrl.text.trim());
                      if (v == null || v <= 0) {
                        ss(() => err = 'Enter a positive amount');
                        return;
                      }
                      ss(() => saving = true);
                      final nav = Navigator.of(ctx);
                      try {
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .set({
                          'budget_limits': {category: v}
                        }, SetOptions(merge: true));
                        nav.pop();
                      } catch (_) {
                        ss(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Set Limit'),
            ),
          ],
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to access Budget Planner')),
      );
    }

    final primary = Theme.of(context).colorScheme.primary;
    final topPadding = MediaQuery.of(context).padding.top;

    return StreamBuilder<DocumentSnapshot>(
      stream: _userStream,
      builder: (context, userSnap) {
        final userData =
            (userSnap.data?.data() as Map<String, dynamic>?) ?? {};
        final settings =
            (userData['settings'] as Map<String, dynamic>?) ?? {};
        final sym = (settings['currency_symbol'] as String?) ?? '\$';
        final savingsGoal =
            (userData['savings_goal'] as num?)?.toDouble() ?? 0.0;
        final rawLimits =
            (userData['budget_limits'] as Map<String, dynamic>?) ?? {};
        final limits =
            rawLimits.map((k, v) => MapEntry(k, (v as num).toDouble()));

        return StreamBuilder<QuerySnapshot>(
          stream: _walletsStream,
          builder: (context, wSnap) {
            double currentBalance = 0;
            for (final d in wSnap.data?.docs ?? []) {
              final data = d.data() as Map<String, dynamic>;
              currentBalance += (data['amount'] ?? 0).toDouble();
            }

            return StreamBuilder<QuerySnapshot>(
              stream: _txStream,
              builder: (context, txSnap) {
                final Map<String, double> catSpent = {};
                double totalSpent = 0;
                for (final d in txSnap.data?.docs ?? []) {
                  final data = d.data() as Map<String, dynamic>;
                  final amt = (data['amount'] ?? 0).toDouble();
                  final cat =
                      (data['category'] as String?) ?? 'Other';
                  catSpent[cat] = (catSpent[cat] ?? 0) + amt;
                  totalSpent += amt;
                }

                // Reconstruct start-of-month balance:
                // wallet.amount is already decremented by all-time spending,
                // adding this month's expenses gives what was available at month start.
                final monthBalance = currentBalance + totalSpent;
                final spendable = (monthBalance - savingsGoal)
                    .clamp(0.0, double.infinity);
                final budgetLeft = spendable - totalSpent;
                final isOver =
                    savingsGoal > 0 && totalSpent > spendable;
                final progress = spendable > 0
                    ? (totalSpent / spendable).clamp(0.0, 1.0)
                    : 0.0;

                final cats = catSpent.keys.toList()
                  ..sort((a, b) =>
                      catSpent[b]!.compareTo(catSpent[a]!));

                final progressColor = isOver
                    ? Colors.red.shade300
                    : progress > 0.8
                        ? Colors.orange.shade300
                        : Colors.white;

                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: const SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.light,
                  ),
                  child: Scaffold(
                    backgroundColor: const Color(0xFFF6F7FB),
                    body: Column(
                      children: [
                        // ── Header ───────────────────────────────────
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.fromLTRB(
                              20, topPadding + 16, 20, 24),
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(28)),
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              const Text('Budget Planner',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  _HStat(
                                    label: 'Month Balance',
                                    value:
                                        '$sym${monthBalance.toStringAsFixed(2)}',
                                  ),
                                  const SizedBox(width: 20),
                                  _HStat(
                                    label: 'Spendable',
                                    value:
                                        '$sym${spendable.toStringAsFixed(2)}',
                                    accent: true,
                                  ),
                                  const SizedBox(width: 20),
                                  _HStat(
                                    label: isOver
                                        ? 'Over Budget'
                                        : 'Budget Left',
                                    value: isOver
                                        ? '$sym${(totalSpent - spendable).toStringAsFixed(2)}'
                                        : '$sym${budgetLeft.toStringAsFixed(2)}',
                                    danger: isOver,
                                    safe: !isOver && savingsGoal > 0,
                                  ),
                                ],
                              ),
                              if (savingsGoal > 0) ...[
                                const SizedBox(height: 14),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '$sym${totalSpent.toStringAsFixed(2)} of $sym${spendable.toStringAsFixed(2)} spent',
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.7),
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      '${(progress * 100).toStringAsFixed(0)}% used',
                                      style: TextStyle(
                                        color: progressColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    backgroundColor: Colors.white24,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(
                                            progressColor),
                                    minHeight: 8,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // ── Body ─────────────────────────────────────
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(
                                16, 16, 16, 24),
                            children: [
                              _SavingsCard(
                                sym: sym,
                                savingsGoal: savingsGoal,
                                monthBalance: monthBalance,
                                primary: primary,
                                onEdit: () => _showSavingsGoalDialog(
                                    savingsGoal, sym),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Spending by Category',
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1A1A2E))),
                                  if (cats.isNotEmpty)
                                    Text(
                                      '$sym${totalSpent.toStringAsFixed(2)} total',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade500),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (cats.isEmpty)
                                _EmptyState()
                              else ...[
                                ...cats.map((cat) => _CategoryTile(
                                      category: cat,
                                      spent: catSpent[cat] ?? 0,
                                      limit: limits[cat] ?? 0,
                                      sym: sym,
                                      onTap: () =>
                                          _showCategoryLimitDialog(
                                              cat,
                                              limits[cat] ?? 0,
                                              sym),
                                    )),
                                const SizedBox(height: 6),
                                if (limits.isEmpty)
                                  Row(
                                    children: [
                                      Icon(Icons.touch_app_outlined,
                                          size: 14,
                                          color: Colors.grey.shade400),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Tap any category to set a monthly limit',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade400),
                                      ),
                                    ],
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// ── Header stat ──────────────────────────────────────────────────────────────

class _HStat extends StatelessWidget {
  final String label;
  final String value;
  final bool accent;
  final bool danger;
  final bool safe;

  const _HStat({
    required this.label,
    required this.value,
    this.accent = false,
    this.danger = false,
    this.safe = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color valueColor = danger
        ? Colors.red.shade200
        : safe
            ? Colors.greenAccent.shade100
            : accent
                ? Colors.white
                : Colors.white70;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 11)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: valueColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

// ── Savings goal card ────────────────────────────────────────────────────────

class _SavingsCard extends StatelessWidget {
  final String sym;
  final double savingsGoal;
  final double monthBalance;
  final Color primary;
  final VoidCallback onEdit;

  const _SavingsCard({
    required this.sym,
    required this.savingsGoal,
    required this.monthBalance,
    required this.primary,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final pct = monthBalance > 0
        ? (savingsGoal / monthBalance * 100).clamp(0.0, 100.0)
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.savings_outlined, color: primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Monthly Savings Goal',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A2E))),
                const SizedBox(height: 2),
                Text(
                  savingsGoal > 0
                      ? '$sym${savingsGoal.toStringAsFixed(2)}  ·  ${pct.toStringAsFixed(0)}% of balance'
                      : 'Not set — tap to add a savings goal',
                  style: TextStyle(
                      fontSize: 12,
                      color: savingsGoal > 0
                          ? Colors.grey.shade600
                          : Colors.orange.shade700),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onEdit,
            icon: Icon(Icons.edit_outlined, size: 20, color: primary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

// ── Category tile ────────────────────────────────────────────────────────────

class _CategoryTile extends StatelessWidget {
  final String category;
  final double spent;
  final double limit;
  final String sym;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.category,
    required this.spent,
    required this.limit,
    required this.sym,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        _kCategoryColors[category] ?? const Color(0xFF6C757D);
    final icon = _kCategoryIcons[category] ?? Icons.category;
    final hasLimit = limit > 0;
    final isOver = hasLimit && spent > limit;
    final progress =
        hasLimit ? (spent / limit).clamp(0.0, 1.0) : 0.0;

    final Color barColor;
    if (isOver) {
      barColor = Colors.red.shade600;
    } else if (hasLimit && progress > 0.8) {
      barColor = Colors.orange.shade600;
    } else {
      barColor = color;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
          border: isOver
              ? Border.all(color: Colors.red.shade200, width: 1)
              : null,
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(category,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: Color(0xFF1A1A2E))),
                      Text(
                        hasLimit
                            ? 'Limit: $sym${limit.toStringAsFixed(2)}'
                            : 'No limit — tap to set one',
                        style: TextStyle(
                            fontSize: 11,
                            color: hasLimit
                                ? Colors.grey.shade500
                                : Colors.grey.shade400),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$sym${spent.toStringAsFixed(2)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: isOver
                              ? Colors.red.shade700
                              : const Color(0xFF1A1A2E)),
                    ),
                    if (hasLimit)
                      Text(
                        isOver
                            ? '$sym${(spent - limit).toStringAsFixed(2)} over'
                            : '$sym${(limit - spent).toStringAsFixed(2)} left',
                        style: TextStyle(
                            fontSize: 11,
                            color: isOver
                                ? Colors.red.shade600
                                : Colors.green.shade600,
                            fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right,
                    size: 18, color: Colors.grey.shade300),
              ],
            ),
            if (hasLimit) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey.shade100,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  minHeight: 6,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Empty state ──────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined,
              size: 52, color: Colors.grey.shade300),
          const SizedBox(height: 14),
          Text('No expenses this month',
              style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 15,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text('Add expenses to see your budget breakdown here',
              style:
                  TextStyle(color: Colors.grey.shade400, fontSize: 13),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
