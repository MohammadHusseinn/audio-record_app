import 'package:flutter/material.dart';
import 'package:audiorecordapp/utils/translations.dart';

class NavbarWidget extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTabChanged;
  final String language;

  const NavbarWidget({
    super.key,
    required this.currentIndex,
    required this.onTabChanged,
    this.language = 'en',
  });

  String t(String key) => AppTranslations.get(key, language);

  

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTabChanged,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.mic),
          label: t('record'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.list),
          label: t('recordings'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings),
          label: t('settings'),
        ),
      ],
    );
  }
}