import 'package:flutter/material.dart';

import '../widgets/placeholder_tab.dart';
import 'profile_screen.dart';

/// Main navigation. Under 600 px: bottom bar. 600 px and above: NavigationRail.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _destinations = [
    (icon: Icons.explore_outlined, selected: Icons.explore, label: 'Discover'),
    (icon: Icons.storefront_outlined, selected: Icons.storefront, label: 'Market'),
    (icon: Icons.picture_as_pdf_outlined, selected: Icons.picture_as_pdf, label: 'Library'),
    (icon: Icons.person_outline, selected: Icons.person, label: 'Profile'),
  ];

  static const _pages = <Widget>[
    PlaceholderTab(
      title: 'Discover',
      icon: Icons.explore,
      message: 'Book search and recommendations arrive in the next step.',
    ),
    PlaceholderTab(
      title: 'Marketplace',
      icon: Icons.storefront,
      message: 'Secondhand listings arrive in a later step.',
    ),
    PlaceholderTab(
      title: 'Library',
      icon: Icons.picture_as_pdf,
      message: 'Your private PDF library arrives in a later step.',
    ),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final body = IndexedStack(index: _index, children: _pages);

        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selected),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final d in _destinations)
                NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selected),
                  label: d.label,
                ),
            ],
          ),
        );
      },
    );
  }
}
