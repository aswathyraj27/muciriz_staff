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
      case 'menu':
        return 0;
      case 'profile':
        return 1;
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
        if (index == 0) onSelectTab('menu');
        if (index == 1) onSelectTab('profile');
      },
      selectedItemColor: const Color(0xFF00626A),
      unselectedItemColor: const Color(0xFF3E494A),
      items: const [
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
      ],
    );
  }
}
