import 'package:flutter/material.dart';
import 'package:smartmari/screens/budget_screen.dart';
import 'package:smartmari/screens/home_screen.dart';
import 'package:smartmari/screens/wallets_screen.dart';
import 'package:smartmari/screens/add_expense_screen.dart';
import 'package:smartmari/screens/profile_screen.dart';
import 'package:smartmari/widgets/app_bottom_nav.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const WalletsScreen(),
    const AddExpenseScreen(),
    const BudgetScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    navIndexNotifier.addListener(() {
      if (mounted) {
        setState(() {
          _currentIndex = navIndexNotifier.value;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: const AppBottomNav(popOnTap: false),
    );
  }
}
