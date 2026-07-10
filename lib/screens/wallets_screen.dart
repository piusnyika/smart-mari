import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class WalletsScreen extends StatefulWidget {
  const WalletsScreen({super.key});

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  late final Stream<QuerySnapshot> _walletsStream;
  late final Stream<QuerySnapshot> _transactionsStream;

  @override
  void initState() {
    super.initState();
    final uid = _user?.uid;
    final now = DateTime.now();
    final monthStart = Timestamp.fromDate(DateTime(now.year, now.month, 1));

    _walletsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('income_sources')
        .orderBy('created_at', descending: true)
        .snapshots();

    _transactionsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .where('created_at', isGreaterThanOrEqualTo: monthStart)
        .snapshots();
  }

  Future<void> _showAddDialog() async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String? nameError;
        String? amountError;
        bool saving = false;

        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Add Wallet'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Wallet name',
                    errorText: nameError,
                  ),
                  onChanged: (_) => setDialogState(() => nameError = null),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Opening balance',
                    prefixText: '\$ ',
                    errorText: amountError,
                    helperText: 'Enter 0 if not yet received',
                  ),
                  onChanged: (_) => setDialogState(() => amountError = null),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    saving ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) {
                          setDialogState(
                              () => nameError = 'Enter a wallet name');
                          return;
                        }
                        final amount =
                            double.tryParse(amountCtrl.text.trim());
                        if (amount == null || amount < 0) {
                          setDialogState(() =>
                              amountError = 'Enter 0 or a positive amount');
                          return;
                        }
                        setDialogState(() => saving = true);
                        final nav = Navigator.of(ctx);
                        try {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(_user!.uid)
                              .collection('income_sources')
                              .add({
                            'name': name,
                            'amount': amount,
                            'created_at': FieldValue.serverTimestamp(),
                          });
                          nav.pop(true);
                        } catch (_) {
                          setDialogState(() => saving = false);
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Add'),
              ),
            ],
          ),
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      nameCtrl.dispose();
      amountCtrl.dispose();
    });

    if (ok == true && mounted) {
      messenger.showSnackBar(const SnackBar(content: Text('Wallet added')));
    }
  }

  Future<void> _showTopUpDialog(String docId, String name) async {
    final amountCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String? amountError;
        bool saving = false;

        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text('Top up $name'),
            content: TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Amount to add',
                prefixText: '\$ ',
                errorText: amountError,
              ),
              onChanged: (_) => setDialogState(() => amountError = null),
            ),
            actions: [
              TextButton(
                onPressed:
                    saving ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final amount =
                            double.tryParse(amountCtrl.text.trim());
                        if (amount == null || amount <= 0) {
                          setDialogState(() =>
                              amountError = 'Enter a positive amount');
                          return;
                        }
                        setDialogState(() => saving = true);
                        final nav = Navigator.of(ctx);
                        try {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(_user!.uid)
                              .collection('income_sources')
                              .doc(docId)
                              .update(
                                  {'amount': FieldValue.increment(amount)});
                          nav.pop(true);
                        } catch (_) {
                          setDialogState(() => saving = false);
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Top Up'),
              ),
            ],
          ),
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 300), amountCtrl.dispose);

    if (ok == true && mounted) {
      messenger
          .showSnackBar(const SnackBar(content: Text('Wallet topped up')));
    }
  }

  Future<void> _showEditDialog(
      String docId, String currentName, double currentAmount) async {
    final nameCtrl = TextEditingController(text: currentName);
    final amountCtrl =
        TextEditingController(text: currentAmount.toStringAsFixed(2));
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String? nameError;
        String? amountError;
        bool saving = false;

        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Edit Wallet'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Wallet name',
                    errorText: nameError,
                  ),
                  onChanged: (_) => setDialogState(() => nameError = null),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Current balance',
                    prefixText: '\$ ',
                    errorText: amountError,
                    helperText: 'Use this only to correct an error',
                  ),
                  onChanged: (_) =>
                      setDialogState(() => amountError = null),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    saving ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) {
                          setDialogState(
                              () => nameError = 'Enter a wallet name');
                          return;
                        }
                        final amount =
                            double.tryParse(amountCtrl.text.trim());
                        if (amount == null || amount < 0) {
                          setDialogState(() =>
                              amountError = 'Enter 0 or a positive amount');
                          return;
                        }
                        setDialogState(() => saving = true);
                        final nav = Navigator.of(ctx);
                        try {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(_user!.uid)
                              .collection('income_sources')
                              .doc(docId)
                              .update({'name': name, 'amount': amount});
                          nav.pop(true);
                        } catch (_) {
                          setDialogState(() => saving = false);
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
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      nameCtrl.dispose();
      amountCtrl.dispose();
    });

    if (ok == true && mounted) {
      messenger
          .showSnackBar(const SnackBar(content: Text('Wallet updated')));
    }
  }

  Future<void> _deleteWallet(String docId) async {
    final messenger = ScaffoldMessenger.of(context);
    final should = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Wallet'),
        content: const Text('Remove this wallet? Your expense records will not be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (should == true) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .collection('income_sources')
          .doc(docId)
          .delete();
      if (mounted) messenger.showSnackBar(const SnackBar(content: Text('Wallet deleted')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Wallets')),
        body: const Center(child: Text('Please sign in to manage wallets')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Wallets')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _walletsStream,
        builder: (context, walletsSnap) {
          if (walletsSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final wallets = walletsSnap.data?.docs ?? [];
          if (wallets.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.account_balance_wallet_outlined,
                      size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text('No wallets yet',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text('Tap + to add your first wallet',
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                ],
              ),
            );
          }

          return StreamBuilder<QuerySnapshot>(
            stream: _transactionsStream,
            builder: (context, txSnap) {
              // Aggregate this month's spending per wallet
              final Map<String, double> spent = {};
              for (final doc in txSnap.data?.docs ?? []) {
                final data = doc.data() as Map<String, dynamic>;
                final walletId = (data['wallet_id'] ?? '').toString();
                final amount = (data['amount'] ?? data['value'] ?? 0).toDouble();
                if (walletId.isNotEmpty) {
                  spent[walletId] = (spent[walletId] ?? 0) + amount;
                }
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: wallets.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final doc = wallets[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? 'Unnamed').toString();
                  final remaining = (data['amount'] ?? 0).toDouble();
                  final monthSpent = spent[doc.id] ?? 0.0;
                  final isOverspent = remaining < 0;
                  // Progress = share of this month's starting balance that's been spent
                  final monthStart = remaining + monthSpent;
                  final spendRatio = monthStart <= 0
                      ? (monthSpent > 0 ? 1.0 : 0.0)
                      : (monthSpent / monthStart).clamp(0.0, 1.0);

                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header: name + edit/delete
                        Row(
                          children: [
                            const Icon(Icons.account_balance_wallet, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600, fontSize: 16)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              color: Colors.blue,
                              tooltip: 'Edit',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _showEditDialog(doc.id, name, remaining),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              color: Colors.red,
                              tooltip: 'Delete',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deleteWallet(doc.id),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Stats row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _StatLabel(
                              label: 'Balance',
                              value: '\$${remaining.toStringAsFixed(2)}',
                            ),
                            _StatLabel(
                              label: 'Spent (month)',
                              value: '\$${monthSpent.toStringAsFixed(2)}',
                              valueColor: monthSpent > 0 ? Colors.orange.shade700 : null,
                            ),
                            _StatLabel(
                              label: 'Remaining',
                              value: isOverspent
                                  ? '-\$${remaining.abs().toStringAsFixed(2)}'
                                  : '\$${remaining.toStringAsFixed(2)}',
                              valueColor: isOverspent ? Colors.red : Colors.green.shade700,
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        // Spend progress bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: spendRatio,
                            minHeight: 6,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isOverspent ? Colors.red : Colors.green.shade600,
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Top Up button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _showTopUpDialog(doc.id, name),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Top Up'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.primary,
                              side: BorderSide(
                                  color: Theme.of(context).colorScheme.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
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
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _StatLabel extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatLabel({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor ?? Colors.black87)),
      ],
    );
  }
}
