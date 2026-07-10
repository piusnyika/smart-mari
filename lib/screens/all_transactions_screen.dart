import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

enum _ClearPeriod { today, thisWeek, thisMonth, thisYear, allTime }

extension _ClearPeriodLabel on _ClearPeriod {
  String get label {
    switch (this) {
      case _ClearPeriod.today:
        return 'Today';
      case _ClearPeriod.thisWeek:
        return 'This Week';
      case _ClearPeriod.thisMonth:
        return 'This Month';
      case _ClearPeriod.thisYear:
        return 'This Year';
      case _ClearPeriod.allTime:
        return 'All Time';
    }
  }

  IconData get icon {
    switch (this) {
      case _ClearPeriod.today:
        return Icons.today;
      case _ClearPeriod.thisWeek:
        return Icons.view_week;
      case _ClearPeriod.thisMonth:
        return Icons.calendar_month;
      case _ClearPeriod.thisYear:
        return Icons.calendar_today;
      case _ClearPeriod.allTime:
        return Icons.delete_forever;
    }
  }

  DateTime get cutoff {
    final now = DateTime.now();
    switch (this) {
      case _ClearPeriod.today:
        return DateTime(now.year, now.month, now.day);
      case _ClearPeriod.thisWeek:
        return now.subtract(Duration(days: now.weekday - 1));
      case _ClearPeriod.thisMonth:
        return DateTime(now.year, now.month, 1);
      case _ClearPeriod.thisYear:
        return DateTime(now.year, 1, 1);
      case _ClearPeriod.allTime:
        return DateTime(2000);
    }
  }
}

class AllTransactionsScreen extends StatefulWidget {
  const AllTransactionsScreen({super.key});

  @override
  State<AllTransactionsScreen> createState() => _AllTransactionsScreenState();
}

class _AllTransactionsScreenState extends State<AllTransactionsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  final TextEditingController _searchController = TextEditingController();
  late final Stream<QuerySnapshot> _stream;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  bool _isClearing = false;

  @override
  void initState() {
    super.initState();
    _stream = _user == null
        ? const Stream.empty()
        : FirebaseFirestore.instance
            .collection('users')
            .doc(_user.uid)
            .collection('transactions')
            .orderBy('created_at', descending: true)
            .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<QueryDocumentSnapshot> _filter(List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final name = (data['name'] ?? data['category'] ?? '').toString().toLowerCase();
      final category = (data['category'] ?? 'Uncategorized').toString();

      final matchesSearch = _searchQuery.isEmpty ||
          name.contains(_searchQuery.toLowerCase()) ||
          category.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCategory = _selectedCategory == 'All' || category == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  Set<String> _categories(List<QueryDocumentSnapshot> docs) {
    final cats = docs
        .map((d) => ((d.data() as Map<String, dynamic>)['category'] ?? 'Uncategorized').toString())
        .toSet();
    return {'All', ...cats};
  }

  double _total(List<QueryDocumentSnapshot> docs) => docs.fold(
      0.0,
      (acc, doc) =>
          acc +
          ((doc.data() as Map<String, dynamic>)['amount'] ??
                  (doc.data() as Map<String, dynamic>)['value'] ??
                  0)
              .toDouble());

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    return '${diff.inMinutes}m ago';
  }

  void _showClearSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.delete_sweep, color: Colors.red),
                const SizedBox(width: 10),
                const Text(
                  'Clear Transactions',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Choose which transactions to delete. This cannot be undone.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            for (final period in _ClearPeriod.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(period.icon, color: Colors.red, size: 20),
                ),
                title: Text(period.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_periodSubtitle(period), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmClear(period);
                },
              ),
          ],
        ),
      ),
    );
  }

  String _periodSubtitle(_ClearPeriod period) {
    switch (period) {
      case _ClearPeriod.today:
        return 'Delete all transactions from today';
      case _ClearPeriod.thisWeek:
        return 'Delete transactions from this week';
      case _ClearPeriod.thisMonth:
        return 'Delete transactions from this month';
      case _ClearPeriod.thisYear:
        return 'Delete transactions from this year';
      case _ClearPeriod.allTime:
        return 'Delete every transaction';
    }
  }

  Future<void> _confirmClear(_ClearPeriod period) async {
    if (_user == null) return;

    // Count how many will be deleted so we can show the user
    final cutoff = Timestamp.fromDate(period.cutoff);
    final preview = await FirebaseFirestore.instance
        .collection('users')
        .doc(_user.uid)
        .collection('transactions')
        .where('created_at', isGreaterThanOrEqualTo: cutoff)
        .get();

    final count = preview.docs.length;
    if (!mounted) return;

    if (count == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No transactions found for "${period.label}"')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            Text('Clear ${period.label}'),
          ],
        ),
        content: Text(
          'This will permanently delete $count transaction${count == 1 ? '' : 's'} '
          'from ${period.label.toLowerCase()}. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Delete $count'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _deleteBatch(preview.docs);
  }

  Future<void> _deleteBatch(List<QueryDocumentSnapshot> docs) async {
    if (_user == null) return;
    setState(() => _isClearing = true);

    try {
      // Firestore batch writes max out at 500 — chunk them
      const chunkSize = 400;
      for (var i = 0; i < docs.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final chunk = docs.skip(i).take(chunkSize);
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${docs.length} transaction${docs.length == 1 ? '' : 's'} deleted'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isClearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Transactions'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          if (_isClearing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))),
            )
          else
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Clear transactions',
              onPressed: _showClearSheet,
            ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search transactions...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),

          // Transaction list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allDocs = snapshot.data?.docs ?? [];
                final categories = _categories(allDocs);
                final filtered = _filter(allDocs);

                return Column(
                  children: [
                    // Category chips
                    SizedBox(
                      height: 48,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        children: categories.map((cat) {
                          final selected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(cat),
                              selected: selected,
                              onSelected: (_) => setState(() => _selectedCategory = cat),
                              selectedColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                              checkmarkColor: Theme.of(context).colorScheme.primary,
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // Results count
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${filtered.length} transaction${filtered.length == 1 ? '' : 's'}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                          if (filtered.isNotEmpty)
                            Text(
                              'Total: \$${_total(filtered).toStringAsFixed(2)}',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),

                    // List
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.receipt_long, size: 48, color: Colors.grey.shade300),
                                  const SizedBox(height: 12),
                                  Text(
                                    _searchQuery.isNotEmpty
                                        ? 'No results for "$_searchQuery"'
                                        : 'No transactions yet',
                                    style: TextStyle(color: Colors.grey.shade500),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (context, i) {
                                final data = filtered[i].data() as Map<String, dynamic>;
                                final name = (data['name'] ?? data['category'] ?? 'Transaction').toString();
                                final amt = (data['amount'] ?? data['value'] ?? 0).toDouble();
                                final type = (data['type'] ?? '').toString().toLowerCase();
                                final category = (data['category'] ?? 'Uncategorized').toString();
                                final ts = data['created_at'];
                                DateTime date = DateTime.now();
                                if (ts is Timestamp) date = ts.toDate();
                                final isExpense = type == 'expense' || (type.isEmpty && amt >= 0);
                                final color = isExpense ? Colors.red : Colors.green;
                                final icon = isExpense ? Icons.arrow_upward : Icons.arrow_downward;

                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(icon, color: color, size: 18),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                            ),
                                            Text(
                                              '$category • ${_timeAgo(date)}',
                                              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${isExpense ? '-' : '+'}\$${amt.abs().toStringAsFixed(2)}',
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
