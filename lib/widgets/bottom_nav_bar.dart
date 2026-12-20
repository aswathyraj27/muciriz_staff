import 'package:flutter/material.dart';

class BottomNavBar extends StatelessWidget {
  final String activeTab;
  final Function(String tab) onSelectTab;

  const BottomNavBar({
    Key? key,
    required this.activeTab,
    required this.onSelectTab,
  }) : super(key: key);

  int _getSelectedIndex() {
    switch (activeTab) {
      case 'orders':
        return 0;
      case 'menu':
        return 1;
      case 'profile':
        return 2;
      case 'settings':
        return 3;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      currentIndex: _getSelectedIndex(),
      onTap: (index) {
        if (index == 0) onSelectTab('orders');
        if (index == 1) onSelectTab('menu');
        if (index == 2) onSelectTab('profile');
        if (index == 3) onSelectTab('settings');
      },
      selectedItemColor: const Color(0xFF00626A),
      unselectedItemColor: const Color(0xFF3E494A),
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.list_alt),
          activeIcon: Icon(Icons.list_alt, color: Color(0xFF00626A)),
          label: 'Orders',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.grid_view_outlined),
          activeIcon: Icon(Icons.grid_view, color: Color(0xFF00626A)),
          label: 'Menu',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          activeIcon: Icon(Icons.person, color: Color(0xFF00626A)),
          label: 'Profile',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.settings_outlined),
          activeIcon: Icon(Icons.settings, color: Color(0xFF00626A)),
          label: 'Settings',
        ),
      ],
    );
  }
}
