import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smartmari/screens/all_transactions_screen.dart';
import 'package:smartmari/widgets/app_bottom_nav.dart';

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
  'Food & Groceries': Color(0xFFE53935),
  'Transport': Color(0xFF00ACC1),
  'Bills & Utilities': Color(0xFFFB8C00),
  'Entertainment': Color(0xFF8E24AA),
  'Health & Medical': Color(0xFFE91E63),
  'Shopping': Color(0xFFD81B60),
  'Education': Color(0xFF1E88E5),
  'Housing & Rent': Color(0xFF43A047),
  'Travel': Color(0xFF00897B),
  'Personal Care': Color(0xFFFF7043),
  'Other': Color(0xFF757575),
};

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final User? user = FirebaseAuth.instance.currentUser;

  late final Stream<QuerySnapshot> _transactionsStream;
  late final Stream<QuerySnapshot> _recentActivityStream;
  late final Stream<QuerySnapshot> _walletsStream;
  late final Stream<DocumentSnapshot> _userStream;
  late String _tip;
  int _tipIndex = 0;

  static const List<String> _tips = [
    'Track every expense, no matter how small. Small daily costs add up significantly over a month.',
    'Use the 50/30/20 rule: 50% for needs, 30% for wants, and 20% for savings.',
    'Review your spending at the end of each week to catch budget leaks early.',
    'Avoid impulse purchases by waiting 24 hours before buying non-essential items.',
    'Pay yourself first — transfer to savings the moment your income arrives.',
    'Compare prices before buying. A few minutes of research can save you money.',
    'Cancel subscriptions you haven\'t used in the last 30 days.',
    'Cook meals at home more often. Eating out is one of the fastest ways to overspend.',
    'Set a specific savings goal with a deadline — it makes saving more motivating.',
    'Use cash or a debit card instead of credit to stay within your actual budget.',
    'Automate bill payments to avoid late fees that eat into your savings.',
    'Buy in bulk for items you use regularly to reduce the per-unit cost.',
    'Shop with a list. Unplanned purchases account for a large portion of overspending.',
    'Check your bank statements monthly to spot any unexpected charges or errors.',
    'Build an emergency fund covering 3–6 months of expenses before investing.',
    'Small savings compound over time — even \$5 a day becomes \$1,825 in a year.',
    'Avoid lifestyle inflation: when your income rises, increase savings — not spending.',
    'Use public transport when possible to significantly cut transport costs.',
    'Negotiate bills annually — insurance, internet, and utilities are often negotiable.',
    'Track net worth monthly, not just spending, to see your real financial progress.',
  ];

  @override
  void initState() {
    super.initState();
    final uid = user?.uid;
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);

    _transactionsStream = userRef
        .collection('transactions')
        .orderBy('created_at', descending: true)
        .snapshots();

    _recentActivityStream = userRef
        .collection('transactions')
        .orderBy('created_at', descending: true)
        .limit(3)
        .snapshots();

    _walletsStream = userRef
        .collection('income_sources')
        .orderBy('created_at', descending: true)
        .snapshots();

    _userStream = userRef.snapshots();

    final now = DateTime.now();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    _tipIndex = dayOfYear % _tips.length;
    _tip = _tips[_tipIndex];
  }

  void _refreshTip() {
    setState(() {
      _tipIndex = (_tipIndex + 1) % _tips.length;
      _tip = _tips[_tipIndex];
    });
  }

  void _prevTip() {
    setState(() {
      _tipIndex = (_tipIndex - 1 + _tips.length) % _tips.length;
      _tip = _tips[_tipIndex];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Mari'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _showSpendingAlerts(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDashboardSummary(),
            const SizedBox(height: 16),
            _buildSavingsCard(),
            const SizedBox(height: 20),
            _buildQuickActions(),
            const SizedBox(height: 20),
            _buildRecentActivity(),
            const SizedBox(height: 20),
            _buildFinancialTip(),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardSummary() {
    return StreamBuilder<QuerySnapshot>(
      stream: _transactionsStream,
      builder: (context, txSnap) {
        final docs = txSnap.data?.docs ?? [];
        return StreamBuilder<QuerySnapshot>(
          stream: _walletsStream,
          builder: (context, walletsSnap) {
            final wallets = walletsSnap.data?.docs ?? [];
            final isLoading = txSnap.connectionState == ConnectionState.waiting ||
                walletsSnap.connectionState == ConnectionState.waiting;
            final tot = _total(docs, wallets);
            final inc = _monthlyIncome(docs, wallets);
            final exp = _expenses(docs);

            return SizedBox(
              height: 275,
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    height: 140,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Theme.of(context).colorScheme.primary,
                          const Color(0xFF2E7D32),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12, top: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(_greetingIcon(), color: Colors.white, size: 24),
                              const SizedBox(width: 8),
                              Text(
                                _getGreeting(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          StreamBuilder<DocumentSnapshot>(
                            stream: _userStream,
                            builder: (context, snapshot) {
                              if (snapshot.hasData && snapshot.data!.exists) {
                                final userData = snapshot.data!.data() as Map<String, dynamic>;
                                final username = userData['username'] ?? user?.displayName ?? 'User';
                                return Text(
                                  username,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                );
                              }
                              return const Text(
                                'Welcome back!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Ready to check your finances today?',
                            style: TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 125,
                    left: 12,
                    right: 12,
                    child: Container(
                      height: 145,
                      decoration: BoxDecoration(
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromRGBO(47, 125, 121, 0.3),
                            offset: Offset(0, 6),
                            blurRadius: 12,
                            spreadRadius: 6,
                          ),
                        ],
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total Balance',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 16,
                                    color: Colors.white,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.more_horiz, color: Colors.white),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => const AllTransactionsScreen()),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            isLoading
                                ? const Text(
                                    '--',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                      color: Colors.white70,
                                    ),
                                  )
                                : Text(
                                    '\$ ${tot.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                      color: tot < 0 ? Colors.red.shade200 : Colors.white,
                                    ),
                                  ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Income', style: TextStyle(color: Colors.white70)),
                                    isLoading
                                        ? const Text('--', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600))
                                        : Text('\$ ${inc.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text('Expenses', style: TextStyle(color: Colors.white70)),
                                    isLoading
                                        ? const Text('--', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600))
                                        : Text('\$ ${exp.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  double _incomeFromWallets(List<QueryDocumentSnapshot> wallets) {
    double t = 0.0;
    for (final w in wallets) {
      final data = w.data() as Map<String, dynamic>;
      t += (data['amount'] ?? 0).toDouble();
    }
    return t;
  }

  double _expenses(List<QueryDocumentSnapshot> docs) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    double t = 0.0;
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      final ts = data['created_at'];
      // Only count expenses from the current month
      if (ts is Timestamp && ts.toDate().isBefore(monthStart)) continue;
      t += (data['amount'] ?? data['value'] ?? 0).toDouble();
    }
    return t;
  }

  // wallet.amount is the true current balance (spending already decrements it).
  // "Income" = balance + what was spent this month = what you had at month start.
  double _total(List<QueryDocumentSnapshot> docs, List<QueryDocumentSnapshot> wallets) {
    return _incomeFromWallets(wallets);
  }

  // Only add back expenses that actually came from a wallet. No-wallet expenses
  // never decremented any wallet amount, so they must not inflate this figure.
  double _monthlyIncome(List<QueryDocumentSnapshot> docs, List<QueryDocumentSnapshot> wallets) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    double walletLinkedExpenses = 0.0;
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      final ts = data['created_at'];
      if (ts is Timestamp && ts.toDate().isBefore(monthStart)) continue;
      final walletId = (data['wallet_id'] ?? '').toString();
      if (walletId.isEmpty) continue;
      walletLinkedExpenses += (data['amount'] ?? data['value'] ?? 0).toDouble();
    }
    return _incomeFromWallets(wallets) + walletLinkedExpenses;
  }

  Widget _buildSavingsCard() {
    return StreamBuilder<DocumentSnapshot>(
      stream: _userStream,
      builder: (context, userSnap) {
        final userData = userSnap.data?.exists == true
            ? userSnap.data!.data() as Map<String, dynamic>
            : <String, dynamic>{};
        final goal = (userData['savings_goal'] ?? 0).toDouble();

        return StreamBuilder<QuerySnapshot>(
          stream: _walletsStream,
          builder: (context, walletsSnap) {
            final balance = (walletsSnap.data?.docs ?? []).fold(0.0,
                (acc, d) => acc + ((d.data() as Map<String, dynamic>)['amount'] ?? 0).toDouble());

            final primary = Theme.of(context).colorScheme.primary;

            // No goal set yet
            if (goal <= 0) {
              return GestureDetector(
                onTap: () => navIndexNotifier.value = 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.savings_outlined, color: primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('No savings goal set',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            SizedBox(height: 2),
                            Text('Tap to set a monthly savings target in Budget',
                                style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.grey.shade400),
                    ],
                  ),
                ),
              );
            }

            final progress = (balance / goal).clamp(0.0, 1.0);
            final met = balance >= goal;
            final shortfall = goal - balance;

            return GestureDetector(
              onTap: () => navIndexNotifier.value = 3,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: (met ? Colors.green : primary).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            met ? Icons.check_circle_outline : Icons.savings_outlined,
                            color: met ? Colors.green : primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Savings Goal',
                                  style: TextStyle(fontSize: 12, color: Colors.grey)),
                              Text('\$${goal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 16)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              met ? 'Goal met!' : '\$${shortfall.toStringAsFixed(2)} to go',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: met ? Colors.green : Colors.orange.shade700,
                              ),
                            ),
                            Text(
                              'Balance: \$${balance.toStringAsFixed(2)}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            met ? Colors.green : primary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(progress * 100).toStringAsFixed(0)}% of goal saved',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Actions',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(QuickAction(
                icon: Icons.account_balance_wallet,
                title: 'Wallets',
                subtitle: 'Add your income',
                color: Colors.orange,
                onTap: () => navIndexNotifier.value = 1,
              )),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(QuickAction(
                icon: Icons.payment,
                title: 'Add Expense',
                subtitle: 'Record a new expense',
                color: Colors.red,
                onTap: () => navIndexNotifier.value = 2,
              )),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActionCard(QuickAction action) {
    return InkWell(
      onTap: action.onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: action.color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: action.color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(action.icon, color: action.color, size: 32),
            const SizedBox(height: 8),
            Text(
              action.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: action.color,
              ),
            ),
            Text(
              action.subtitle,
              style: TextStyle(
                fontSize: 12,
                color: action.color.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return StreamBuilder<QuerySnapshot>(
      stream: _recentActivityStream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final primary = Theme.of(context).colorScheme.primary;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Recent Activity',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const AllTransactionsScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('View All',
                            style: TextStyle(
                                color: primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward_ios,
                            size: 11, color: primary),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                  child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(strokeWidth: 2),
              ))
            else if (docs.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 48, color: Colors.grey.shade300),
                    const SizedBox(height: 10),
                    Text('No transactions yet',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade500)),
                    const SizedBox(height: 4),
                    Text('Tap + to record your first expense',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade400)),
                  ],
                ),
              )
            else
              Container(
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
                child: Column(
                  children: [
                    for (int i = 0; i < docs.length; i++) ...[
                      if (i > 0)
                        Divider(
                            height: 1,
                            indent: 68,
                            endIndent: 16,
                            color: Colors.grey.shade100),
                      Builder(builder: (context) {
                        final data =
                            docs[i].data() as Map<String, dynamic>;
                        final name = (data['name'] ??
                                data['category'] ??
                                'Transaction')
                            .toString();
                        final category =
                            (data['category'] ?? 'Other').toString();
                        final amt =
                            (data['amount'] ?? data['value'] ?? 0)
                                .toDouble();
                        final ts = data['created_at'];
                        final date = ts is Timestamp
                            ? ts.toDate()
                            : DateTime.now();

                        final catColor =
                            _kCategoryColors[category] ??
                                const Color(0xFF9E9E9E);
                        final catIcon =
                            _kCategoryIcons[category] ??
                                Icons.more_horiz;

                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 0),
                          minVerticalPadding: 6,
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color:
                                  catColor.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(catIcon,
                                color: catColor, size: 17),
                          ),
                          title: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14),
                          ),
                          subtitle: Row(
                            children: [
                              Text(_timeAgo(date),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500)),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: catColor
                                      .withValues(alpha: 0.1),
                                  borderRadius:
                                      BorderRadius.circular(10),
                                ),
                                child: Text(category,
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: catColor,
                                        fontWeight:
                                            FontWeight.w600)),
                              ),
                            ],
                          ),
                          trailing: Text(
                            '-\$${amt.toStringAsFixed(2)}',
                            style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w700,
                                fontSize: 14),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'yesterday';
    return '${diff.inDays}d ago';
  }

  Widget _buildFinancialTip() {
    // Rotate through a small set of accent gradients keyed by tip index
    const tipGradients = [
      [Color(0xFF1B5E20), Color(0xFF2E7D32)],
      [Color(0xFF0D47A1), Color(0xFF1565C0)],
      [Color(0xFF4A148C), Color(0xFF6A1B9A)],
      [Color(0xFFE65100), Color(0xFFF57C00)],
      [Color(0xFF006064), Color(0xFF00838F)],
    ];
    final grad = tipGradients[_tipIndex % tipGradients.length];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Financial Tip',
            style:
                TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: grad,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: grad[0].withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Badge
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lightbulb,
                        size: 13,
                        color: Colors.amber.shade300),
                    const SizedBox(width: 5),
                    const Text('Tip of the Day',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Quote mark
              Text('"',
                  style: TextStyle(
                      fontSize: 48,
                      height: 0.6,
                      color: Colors.white.withValues(alpha: 0.3),
                      fontWeight: FontWeight.w900)),

              const SizedBox(height: 8),

              Text(
                _tip,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.6,
                    fontWeight: FontWeight.w400),
              ),

              const SizedBox(height: 16),

              // Controls row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_tipIndex + 1} of ${_tips.length}',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12),
                  ),
                  Row(
                    children: [
                      _TipButton(
                          icon: Icons.chevron_left,
                          onTap: _prevTip),
                      const SizedBox(width: 8),
                      _TipButton(
                          icon: Icons.chevron_right,
                          onTap: _refreshTip),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }


  Future<void> _showSpendingAlerts(BuildContext context) async {
    if (user == null) return;

    final now = DateTime.now();
    final monthStart = Timestamp.fromDate(DateTime(now.year, now.month, 1));
    final prevMonthStart = Timestamp.fromDate(DateTime(now.year, now.month - 1, 1));

    // Fetch everything in parallel
    final results = await Future.wait([
      FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('transactions')
          .orderBy('created_at', descending: true)
          .limit(300)
          .get(),
      FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('income_sources')
          .get(),
      FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .get(),
    ]);

    final txDocs = (results[0] as QuerySnapshot).docs;
    final walletDocs = (results[1] as QuerySnapshot).docs;
    final userDoc = results[2] as DocumentSnapshot;

    final userSettings = ((userDoc.data() as Map<String, dynamic>?)?['settings']
            as Map<String, dynamic>?) ??
        {};
    final budgetAlertsOn = (userSettings['budget_alerts'] as bool?) ?? true;
    final walletAlertsOn = (userSettings['low_wallet_alerts'] as bool?) ?? true;
    final savingsAlertsOn = (userSettings['savings_alerts'] as bool?) ?? true;
    final savingsGoal =
        ((userDoc.data() as Map<String, dynamic>?)?['savings_goal'] ?? 0)
            .toDouble();

    // Aggregate spending
    double currentTotal = 0, prevTotal = 0;
    final Map<String, double> categorySpend = {};
    for (final doc in txDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final amt = (data['amount'] ?? data['value'] ?? 0).toDouble();
      final ts = data['created_at'];
      if (ts is! Timestamp) continue;
      if (!ts.toDate().isBefore(monthStart.toDate())) {
        currentTotal += amt;
        final cat = (data['category'] ?? 'Other').toString();
        categorySpend[cat] = (categorySpend[cat] ?? 0) + amt;
      } else if (!ts.toDate().isBefore(prevMonthStart.toDate())) {
        prevTotal += amt;
      }
    }

    final walletTotal = walletDocs.fold(0.0,
        (acc, d) => acc + ((d.data() as Map<String, dynamic>)['amount'] ?? 0).toDouble());

    // Build alerts
    final alerts = <_SpendingAlert>[];

    // 1. Savings goal
    if (savingsAlertsOn && savingsGoal > 0) {
      if (walletTotal >= savingsGoal) {
        alerts.add(_SpendingAlert(
          icon: Icons.celebration,
          color: Colors.green,
          title: 'Savings goal met!',
          message:
              'You have \$${walletTotal.toStringAsFixed(2)} available — '
              '\$${(walletTotal - savingsGoal).toStringAsFixed(2)} above your \$${savingsGoal.toStringAsFixed(2)} goal.',
        ));
      } else {
        final gap = savingsGoal - walletTotal;
        alerts.add(_SpendingAlert(
          icon: Icons.savings_outlined,
          color: Colors.orange,
          title: 'Savings gap',
          message:
              'You need \$${gap.toStringAsFixed(2)} more to reach your '
              '\$${savingsGoal.toStringAsFixed(2)} savings goal this month.',
        ));
      }
    }

    // 2. Wallet balance alerts
    if (walletAlertsOn) {
      for (final w in walletDocs) {
        final data = w.data() as Map<String, dynamic>;
        final balance = (data['amount'] ?? 0).toDouble();
        final name = (data['name'] ?? 'Wallet').toString();
        if (balance <= 0) {
          alerts.add(_SpendingAlert(
            icon: Icons.account_balance_wallet_outlined,
            color: Colors.red,
            title: '$name is empty',
            message: 'Top up $name to continue tracking expenses from it.',
          ));
        } else if (balance < 20) {
          alerts.add(_SpendingAlert(
            icon: Icons.account_balance_wallet_outlined,
            color: Colors.orange,
            title: '$name is low',
            message: 'Only \$${balance.toStringAsFixed(2)} remaining in $name.',
          ));
        }
      }
    }

    // 3. Budget / spending trend
    if (budgetAlertsOn) {
      if (prevTotal > 0) {
        if (currentTotal > prevTotal) {
          final diff = currentTotal - prevTotal;
          alerts.add(_SpendingAlert(
            icon: Icons.trending_up,
            color: Colors.red,
            title: 'Spending up this month',
            message:
                'You\'ve spent \$${diff.toStringAsFixed(2)} more than last month '
                '(\$${currentTotal.toStringAsFixed(2)} vs \$${prevTotal.toStringAsFixed(2)}).',
          ));
        } else {
          final diff = prevTotal - currentTotal;
          alerts.add(_SpendingAlert(
            icon: Icons.trending_down,
            color: Colors.green,
            title: 'Spending down — great work!',
            message:
                'You\'ve spent \$${diff.toStringAsFixed(2)} less than last month '
                '(\$${currentTotal.toStringAsFixed(2)} vs \$${prevTotal.toStringAsFixed(2)}).',
          ));
        }
      } else if (currentTotal > 0) {
        alerts.add(_SpendingAlert(
          icon: Icons.info_outline,
          color: Colors.blue,
          title: 'This month so far',
          message:
              'You\'ve spent \$${currentTotal.toStringAsFixed(2)} this month. '
              'No prior month data to compare yet.',
        ));
      }
    }

    // 4. Top category spike
    if (budgetAlertsOn && categorySpend.isNotEmpty && currentTotal > 0) {
      final top = categorySpend.entries
          .reduce((a, b) => a.value > b.value ? a : b);
      final pct = top.value / currentTotal;
      if (pct > 0.4) {
        alerts.add(_SpendingAlert(
          icon: Icons.pie_chart_outline,
          color: Colors.blue,
          title: '${top.key} dominates spending',
          message:
              '${top.key} accounts for ${(pct * 100).toStringAsFixed(0)}% of '
              'your spending (\$${top.value.toStringAsFixed(2)}). Consider setting a tighter limit.',
        ));
      }
    }

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final primary = Theme.of(ctx).colorScheme.primary;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.9,
          minChildSize: 0.3,
          builder: (_, controller) => Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.notifications_active, color: primary),
                    const SizedBox(width: 10),
                    const Text('Spending Alerts',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Expanded(
                child: alerts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline,
                                size: 56, color: Colors.green.shade400),
                            const SizedBox(height: 12),
                            const Text('All clear!',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('No alerts at the moment.',
                                style: TextStyle(color: Colors.grey.shade500)),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        itemCount: alerts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final a = alerts[i];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: a.color.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: a.color.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: a.color.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(a.icon,
                                      color: a.color, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(a.title,
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: a.color,
                                              fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Text(a.message,
                                          style: TextStyle(
                                              fontSize: 13,
                                              color:
                                                  Colors.grey.shade700)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  IconData _greetingIcon() {
    final hour = DateTime.now().hour;
    if (hour < 12) return Icons.wb_sunny;
    if (hour < 17) return Icons.wb_cloudy;
    return Icons.nights_stay;
  }
}

class _SpendingAlert {
  final IconData icon;
  final Color color;
  final String title;
  final String message;

  const _SpendingAlert({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });
}

class QuickAction {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
}

class _TipButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _TipButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
