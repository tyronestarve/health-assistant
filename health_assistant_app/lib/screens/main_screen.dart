import 'package:flutter/material.dart';
import 'package:health_assistant_app/screens/home_screen.dart';
import 'package:health_assistant_app/screens/stats_screen.dart';
import 'package:health_assistant_app/screens/profile_screen.dart';
import 'package:health_assistant_app/screens/chat_screen.dart';
import 'package:health_assistant_app/screens/injection_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  
  final List<Widget> _screens = const [
    HomeScreen(),
    StatsScreen(),
    InjectionScreen(), // New Tab
    ChatScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed, // Needed for >3 items
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.camera_alt),
            label: 'Tracker',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart),
            label: 'Stats',
          ),
          BottomNavigationBarItem(
             icon: Icon(Icons.vaccines),
             label: 'Meds',
          ),
          BottomNavigationBarItem(
             icon: Icon(Icons.chat),
             label: 'Coach',
          ),
          BottomNavigationBarItem(
             icon: Icon(Icons.person),
             label: 'Profile',
          ),
        ],
      ),
    );
  }
}
