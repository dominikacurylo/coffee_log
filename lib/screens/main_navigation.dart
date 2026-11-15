import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'stats_screen.dart';
import 'tools_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  // Zmienna pamiętająca, na której jesteśmy zakładce (0 = Home)
  int _currentIndex = 0;

  // Lista ekranów do przełączania
  final List<Widget> _screens = [
    const HomeScreen(),
    const StatsScreen(),
    const ToolsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Wyświetla ekran odpowiadający wybranemu numerowi
      body: _screens[_currentIndex],
      
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index; // Zmienia zakładkę po kliknięciu
          });
        },
        selectedItemColor: Colors.brown,
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        elevation: 10,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Insights',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.timer),
            label: 'Tools',
          ),
        ],
      ),
    );
  }
}