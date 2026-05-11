import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'content_creation_hub.dart';
import 'store_screen.dart';
import 'profile_menu_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({Key? key}) : super(key: key);

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  final List<Widget> _screens = [
    const HomeScreen(),
    const ContentCreationHubScreen(),
    const StoreScreen(),
    const ProfileMenuScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.black,
        selectedItemColor: Colors.purpleAccent,
        unselectedItemColor: Colors.white54,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home), label: '홈'),
          BottomNavigationBarItem(
              icon: Icon(Icons.edit), label: '산작'),
          BottomNavigationBarItem(
              icon: Icon(Icons.store), label: '상점'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person), label: '프로필'),
        ],
      ),
    );
  }
}
