import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  late final Stream<QuerySnapshot> _expensesStream;
  String _aiSummary = 'Loading insights...';

  @override
  void initState() {
    super.initState();
    if (_user != null) {
      _expensesStream = FirebaseFirestore.instance
          .collection('users')
          .doc(_user.uid)
          .collection('transactions')
          .orderBy('created_at', descending: true)
          .snapshots();
    } else {
      _expensesStream = const Stream.empty();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAISummary());
  }

  Future<void> _refreshAISummary() async {
    if (_user == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(_user.uid)
        .collection('transactions')
        .orderBy('created_at', descending: true)
        .limit(100)
        .get();

    if (snapshot.docs.isEmpty) {
      if (mounted) {
        setState(() {
          _aiSummary = 'No expense data available to generate insights.';
        });
      }
      return;
    }

    double total = 0;
    final Map<String, double> cat = {};
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final type = (data['type'] ?? '').toString().toLowerCase();
      if (type != 'expense') continue;
      final amt = (data['amount'] ?? data['value'] ?? 0).toDouble();
      final category = (data['category'] ?? 'Uncategorized').toString();
      total += amt;
      cat[category] = (cat[category] ?? 0) + amt;
    }

    final top = cat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final insights = StringBuffer();
    if (total == 0) {
      insights.write('No expenses recorded yet. Start logging to see insights.');
    } else {
      insights.writeln('Total spending: \$${total.toStringAsFixed(2)}');
      if (top.isNotEmpty) {
        insights.writeln('Your biggest spend is ${top[0].key} at \$${top[0].value.toStringAsFixed(2)} (${(top[0].value / total * 100).toStringAsFixed(0)}% of total).');
      }
      if (top.length >= 2) {
        insights.writeln('${top[1].key} is your second highest at \$${top[1].value.toStringAsFixed(2)}.');
      }
      if (top.isNotEmpty && top[0].value / total > 0.4) {
        insights.write('Tip: ${top[0].key} takes up over 40% of your spending — consider setting a tighter limit here.');
      } else if (top.length >= 2) {
        insights.write('Tip: Reducing ${top[0].key} and ${top[1].key} even slightly could meaningfully increase your savings.');
      }
    }

    if (mounted) setState(() => _aiSummary = insights.toString());
  }

  bool _isExpense(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString().toLowerCase();
    return type == 'expense';
  }

  Map<String, double> _categoryTotals(List<QueryDocumentSnapshot> docs) {
    final Map<String, double> res = {};
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      if (!_isExpense(data)) continue;
      final amt = (data['amount'] ?? data['value'] ?? 0).toDouble();
      final cat = (data['category'] ?? 'Uncategorized').toString();
      res[cat] = (res[cat] ?? 0) + amt;
    }
    return res;
  }

  List<double> _monthlyTotals(List<QueryDocumentSnapshot> docs) {
    final now = DateTime.now();
    final List<double> totals = List.filled(12, 0.0);
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      if (!_isExpense(data)) continue;
      final ts = data['created_at'];
      final date = ts is Timestamp ? ts.toDate() : now;
      final monthsAgo = (now.year - date.year) * 12 + (now.month - date.month);
      if (monthsAgo >= 0 && monthsAgo < 12) {
        totals[11 - monthsAgo] += (data['amount'] ?? data['value'] ?? 0).toDouble();
      }
    }
    return totals;
  }

  List<double> _weeklyTotals(List<QueryDocumentSnapshot> docs) {
    final now = DateTime.now();
    final List<double> totals = List.filled(7, 0.0);
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      if (!_isExpense(data)) continue;
      final ts = data['created_at'];
      final date = ts is Timestamp ? ts.toDate() : now;
      final daysAgo = now.difference(date).inDays;
      if (daysAgo >= 0 && daysAgo < 7) {
        totals[6 - daysAgo] += (data['amount'] ?? data['value'] ?? 0).toDouble();
      }
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh AI insights',
            onPressed: () {
              setState(() => _aiSummary = 'Loading insights...');
              _refreshAISummary();
            },
          ),
        ],
      ),
      body: _user == null
          ? const Center(child: Text('Sign in to view analytics'))
          : StreamBuilder<QuerySnapshot>(
              stream: _expensesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_aiSummary),
                        const SizedBox(height: 24),
                        const Center(child: Text('No expense data yet')),
                      ],
                    ),
                  );
                }

                final catTotals = _categoryTotals(docs);
                final monthTotals = _monthlyTotals(docs);
                final weekTotals = _weeklyTotals(docs);

                final curr = monthTotals.isNotEmpty ? monthTotals.last : 0.0;
                final prev = monthTotals.length > 1 ? monthTotals[monthTotals.length - 2] : 0.0;
                final growth = prev == 0 ? null : ((curr - prev) / prev) * 100;
                final growthText = growth == null ? 'No prior data' : '${growth.toStringAsFixed(1)}%';
                final growthColor = growth == null
                    ? Colors.grey
                    : (growth > 0 ? Colors.red : Colors.green);

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // AI summary
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(_aiSummary),
                      ),
                      const SizedBox(height: 16),

                      // Spending growth
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Spending Growth vs Last Month',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          Text(growthText, style: TextStyle(color: growthColor, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Monthly bar chart
                      const Text('Monthly expenses (last 12 months)',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      SizedBox(height: 200, child: _MonthlyBarChart(totals: monthTotals)),
                      const SizedBox(height: 16),

                      // Category pie chart
                      const Text('Category breakdown',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      SizedBox(
                        height: 180,
                        child: PieChart(
                          PieChartData(
                            sections: catTotals.entries.map((e) {
                              final val = e.value;
                              final total = catTotals.values.fold(0.0, (p, n) => p + n);
                              final pct = total == 0 ? 0.0 : val / total;
                              final idx = catTotals.keys.toList().indexOf(e.key);
                              final color = Colors.primaries[idx % Colors.primaries.length];
                              return PieChartSectionData(
                                value: val,
                                title: '${(pct * 100).toStringAsFixed(0)}%',
                                color: color,
                                radius: 50,
                                titleStyle: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Weekly line chart
                      const Text('Weekly trend',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      SizedBox(
                        height: 160,
                        child: LineChart(
                          LineChartData(
                            gridData: FlGridData(show: false),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (v, meta) => Text(
                                    ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][v.toInt() % 7],
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ),
                              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            ),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: weekTotals.asMap().entries
                                    .map((e) => FlSpot(e.key.toDouble(), e.value))
                                    .toList(),
                                isCurved: true,
                                barWidth: 2,
                                color: Theme.of(context).colorScheme.primary,
                                dotData: FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Category legend
                      const Text('Top categories',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      for (final e in (catTotals.entries.toList()
                            ..sort((a, b) => b.value.compareTo(a.value)))
                          .take(10))
                        Builder(builder: (context) {
                          final idx = catTotals.keys.toList().indexOf(e.key);
                          final color = Colors.primaries[idx % Colors.primaries.length];
                          final total = catTotals.values.fold(0.0, (p, n) => p + n);
                          final pct = total == 0 ? 0.0 : (e.value / total * 100);
                          return ListTile(
                            leading: CircleAvatar(backgroundColor: color, radius: 8),
                            title: Text(e.key),
                            subtitle: LinearProgressIndicator(
                              value: total == 0 ? 0 : e.value / total,
                              backgroundColor: Colors.grey.shade200,
                              color: color,
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('\$${e.value.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text('${pct.toStringAsFixed(1)}%',
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  final List<double> totals;

  const _MonthlyBarChart({required this.totals});

  @override
  Widget build(BuildContext context) {
    final maxY = (totals.isEmpty ? 10.0 : totals.reduce((a, b) => a > b ? a : b)) * 1.2 + 1;
    final now = DateTime.now();
    final monthLabels = List.generate(12, (i) {
      final dt = DateTime(now.year, now.month - 11 + i);
      return ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
              'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][dt.month - 1];
    });

    final barGroups = List.generate(12, (i) {
      final val = i < totals.length ? totals[i] : 0.0;
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: val,
            color: Theme.of(context).colorScheme.primary,
            width: 10,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      );
    });

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                final label = (idx >= 0 && idx < monthLabels.length) ? monthLabels[idx] : '';
                return Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: barGroups,
      ),
    );
  }
}
