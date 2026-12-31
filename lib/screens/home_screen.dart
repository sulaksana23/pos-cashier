import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../widgets/motion.dart';
import 'account_screen.dart';
import 'history_screen.dart';
import 'kasir_screen.dart';
import 'shift_screen.dart';

enum HomeTab {
  kasir('Kasir', Icons.storefront_outlined, Icons.storefront),
  history('Riwayat', Icons.receipt_long_outlined, Icons.receipt_long),
  shift('Shift', Icons.point_of_sale_outlined, Icons.point_of_sale),
  account('Akun', Icons.person_outline, Icons.person);

  const HomeTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The parts of the app, with the till always one tap away.
class HomeScreen extends StatefulWidget {
  const HomeScreen(this.state, {super.key});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeTab _tab = HomeTab.kasir;

  /// Past sales are not for cashiers.
  List<HomeTab> get _tabs => [
    for (final tab in HomeTab.values)
      if (tab != HomeTab.history || (widget.state.catalog?.seesSales ?? false))
        tab,
  ];

  void _open(HomeTab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_tabs.contains(tab)) {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HistoryScreen(widget.state, unsentOnly: true),
          ),
        ),
      );
      return;
    }
    setState(() => _tab = tab);
  }

  Widget _icon(HomeTab tab, IconData icon) {
    final waiting = widget.state.waiting.length;
    return Badge(
      isLabelVisible: tab == HomeTab.history && waiting > 0,
      label: Text('$waiting'),
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final tabs = _tabs;
    final current = tabs.contains(_tab) ? _tab : HomeTab.kasir;
    final selling = current == HomeTab.kasir;

    final body = Stack(
      fit: StackFit.expand,
      children: [
        // Kept, so the search and the place in the list survive a look elsewhere.
        Offstage(
          offstage: !selling,
          child: TickerMode(
            enabled: selling,
            // Its own messenger, so messages stay clear of the cart bar.
            child: ScaffoldMessenger(child: KasirScreen(state, onOpen: _open)),
          ),
        ),
        if (!selling)
          Appear(
            key: ValueKey(current),
            child: switch (current) {
              HomeTab.history => HistoryScreen(state),
              HomeTab.shift => ShiftScreen(state),
              _ => AccountScreen(state),
            },
          ),
      ],
    );

    return PopScope(
      canPop: selling,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _open(HomeTab.kasir);
      },
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: tabs.indexOf(current),
                    onDestinationSelected: (i) => _open(tabs[i]),
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final tab in tabs)
                        NavigationRailDestination(
                          icon: _icon(tab, tab.icon),
                          selectedIcon: _icon(tab, tab.selectedIcon),
                          label: Text(tab.label),
                        ),
                    ],
                  ),
                  Expanded(child: body),
                ],
              )
            : body,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: tabs.indexOf(current),
                onDestinationSelected: (i) => _open(tabs[i]),
                destinations: [
                  for (final tab in tabs)
                    NavigationDestination(
                      icon: _icon(tab, tab.icon),
                      selectedIcon: _icon(tab, tab.selectedIcon),
                      label: tab.label,
                    ),
                ],
              ),
      ),
    );
  }
}
