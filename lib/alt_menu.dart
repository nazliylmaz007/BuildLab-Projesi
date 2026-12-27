import 'package:flutter/material.dart';
import 'app_theme.dart';

final ValueNotifier<int> activeAppTab = ValueNotifier<int>(0);

void anaSekmeyeDon(BuildContext context, int index) {
  activeAppTab.value = index;
  Navigator.of(context).popUntil((route) => route.isFirst);
}

class OrtakAltMenu extends StatelessWidget {
  final int seciliIndex;
  final ValueChanged<int> onTap;

  const OrtakAltMenu({
    super.key,
    required this.seciliIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
        selectedIndex: seciliIndex,
        onDestinationSelected: onTap,
        height: 66,
        backgroundColor: AppColors.kartYuzey,
        indicatorColor: const Color(0xFFE4EAFE),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Keşfet',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder_rounded),
            label: 'Projeler',
          ),
          NavigationDestination(
            icon: Icon(Icons.work_outline),
            selectedIcon: Icon(Icons.work_rounded),
            label: 'Kariyer',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Mesajlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      );
  }
}