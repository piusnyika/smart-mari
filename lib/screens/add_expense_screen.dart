import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smartmari/widgets/app_bottom_nav.dart';

const _kCategories = <String, IconData>{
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

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime _date = DateTime.now();
  String? _selectedWalletId;
  String? _selectedCategory;
  bool _submitting = false;
  bool _walletError = false;
  final User? _user = FirebaseAuth.instance.currentUser;
  late final Stream<QuerySnapshot> _walletsStream;

  @override
  void initState() {
    super.initState();
    _walletsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(_user?.uid)
        .collection('income_sources')
        .orderBy('created_at', descending: false)
        .snapshots();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_user == null) return;
    final amountText = _amountController.text.trim();
    final amount = double.tryParse(amountText) ?? 0.0;

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      return;
    }
    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a category')),
      );
      return;
    }
    if (_selectedWalletId == null || _selectedWalletId!.isEmpty) {
      setState(() => _walletError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a wallet to pay from')),
      );
      return;
    }

    setState(() => _submitting = true);

    final description = _descriptionController.text.trim();
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(_user.uid);

    // Write transaction and decrement wallet balance atomically
    final batch = db.batch();
    batch.set(userRef.collection('transactions').doc(), {
      'amount': amount,
      'category': _selectedCategory,
      'name': description.isNotEmpty ? description : _selectedCategory,
      'description': description,
      'created_at': Timestamp.fromDate(_date),
      'type': 'expense',
      'wallet_id': _selectedWalletId,
    });
    batch.update(
      userRef.collection('income_sources').doc(_selectedWalletId),
      {'amount': FieldValue.increment(-amount)},
    );
    await batch.commit();

    if (mounted) {
      setState(() {
        _submitting = false;
        _walletError = false;
        _amountController.clear();
        _descriptionController.clear();
        _selectedCategory = null;
        _selectedWalletId = null;
        _date = DateTime.now();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expense added')),
      );
      navIndexNotifier.value = 0;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    final topPadding = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: Column(
          children: [
            // Top header — extends behind the status bar
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(20, topPadding + 16, 20, 28),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add Expense',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 20),
                  // Big amount input
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('\$',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 36,
                              fontWeight: FontWeight.w300)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 42,
                              fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            hintText: '0.00',
                            hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 42,
                                fontWeight: FontWeight.bold),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Scrollable form body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category
                    const _SectionLabel('Category'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _kCategories.entries.map((e) {
                        final selected = _selectedCategory == e.key;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = e.key),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? primary : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected ? primary : Colors.grey.shade300,
                              ),
                              boxShadow: selected
                                  ? [
                                      BoxShadow(
                                        color: primary.withValues(alpha: 0.25),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      )
                                    ]
                                  : [],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(e.value,
                                    size: 16,
                                    color: selected ? Colors.white : Colors.grey.shade600),
                                const SizedBox(width: 6),
                                Text(
                                  e.key,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: selected ? Colors.white : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 20),

                    // Description
                    const _SectionLabel('Description'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _descriptionController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'e.g. Groceries at Shoprite',
                        hintStyle: TextStyle(color: Colors.grey.shade400),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Wallet selection — required
                    const _SectionLabel('Pay from *'),
                    const SizedBox(height: 10),
                    StreamBuilder<QuerySnapshot>(
                      stream: _walletsStream,
                      builder: (context, snap) {
                        final wallets = snap.data?.docs ?? [];
                        if (wallets.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.orange.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    color: Colors.orange.shade600, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'No wallets yet — add one in the Wallets tab first.',
                                    style: TextStyle(
                                        color: Colors.orange.shade700,
                                        fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: wallets.map((w) {
                                final data = w.data() as Map<String, dynamic>;
                                final name =
                                    (data['name'] ?? 'Wallet').toString();
                                // wallet.amount IS the current balance —
                                // it is already decremented by each past expense.
                                final remaining =
                                    (data['amount'] ?? 0).toDouble();
                                final empty = remaining <= 0;

                                if (empty && _selectedWalletId == w.id) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) => setState(
                                          () => _selectedWalletId = null));
                                }

                                return _WalletChip(
                                  label: name,
                                  sublabel: empty
                                      ? 'No funds'
                                      : '\$${remaining.toStringAsFixed(2)} left',
                                  selected: _selectedWalletId == w.id,
                                  disabled: empty,
                                  onTap: empty
                                      ? () => ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content: Text(
                                                  '$name has no funds. Top it up first.')))
                                      : () => setState(() {
                                            _selectedWalletId = w.id;
                                            _walletError = false;
                                          }),
                                  primary: primary,
                                );
                              }).toList(),
                            ),
                            if (_walletError)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'Please select a wallet to pay from',
                                  style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontSize: 12),
                                ),
                              ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // Date
                    const _SectionLabel('Date'),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today,
                                size: 18, color: primary),
                            const SizedBox(width: 12),
                            Text(
                              _formatDate(_date),
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                            const Spacer(),
                            Icon(Icons.chevron_right,
                                color: Colors.grey.shade400),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Submit
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(
                                        Colors.white)),
                              )
                            : const Text('Add Expense',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600)),
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87));
  }
}

class _WalletChip extends StatelessWidget {
  final String label;
  final String? sublabel;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;
  final Color primary;

  const _WalletChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.primary,
    this.sublabel,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = disabled
        ? Colors.grey.shade100
        : selected
            ? primary
            : Colors.white;
    final borderColor = disabled
        ? Colors.grey.shade300
        : selected
            ? primary
            : Colors.grey.shade300;
    final iconColor = disabled
        ? Colors.grey.shade400
        : selected
            ? Colors.white
            : Colors.grey.shade600;
    final labelColor = disabled
        ? Colors.grey.shade400
        : selected
            ? Colors.white
            : Colors.black87;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
          boxShadow: selected && !disabled
              ? [
                  BoxShadow(
                    color: primary.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.account_balance_wallet, size: 14, color: iconColor),
                const SizedBox(width: 6),
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: labelColor)),
              ],
            ),
            if (sublabel != null) ...[
              const SizedBox(height: 2),
              Text(sublabel!,
                  style: TextStyle(
                      fontSize: 11,
                      color: disabled
                          ? Colors.grey.shade400
                          : selected
                              ? Colors.white.withValues(alpha: 0.8)
                              : Colors.grey.shade500)),
            ],
          ],
        ),
      ),
    );
  }
}
