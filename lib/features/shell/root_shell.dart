import 'package:material_ui/material_ui.dart';

import '../../app/reda_tabs.dart';
import '../../app/theme/reda_theme.dart';
import '../adhkar/adhkar_screen.dart';
import '../circles/circles_screen.dart';
import '../home/home_screen.dart';
import '../more/more_screen.dart';
import '../prayer/prayer_controller.dart';
import '../../quran/quran_home_screen.dart';
import '../settings/settings_store.dart';

/// الهيكل الرئيسي: خمسة أقسام وشريط تنقل سفلي.
class RootShell extends StatefulWidget {
  const RootShell({super.key, required this.prayers, required this.settings});

  final PrayerController prayers;
  final SettingsStore settings;

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  void _go(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RedaColors.bg,
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(
            prayers: widget.prayers,
            settings: widget.settings,
            onOpenTab: (RedaTab tab) => _go(tab.index),
          ),
          const QuranHomeScreen(),
          const AdhkarScreen(),
          const CirclesScreen(),
          MoreScreen(prayers: widget.prayers, settings: widget.settings),
        ],
      ),
      bottomNavigationBar: RedaNavBar(index: _index, onChanged: _go),
    );
  }
}

/// شريط التنقل السفلي بهوية REDA.
class RedaNavBar extends StatelessWidget {
  const RedaNavBar({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const List<({IconData icon, String label})> _items =
      <({IconData icon, String label})>[
    (icon: Icons.home_rounded, label: 'الرئيسية'),
    (icon: Icons.menu_book_rounded, label: 'القرآن'),
    (icon: Icons.auto_stories_rounded, label: 'الأذكار'),
    (icon: Icons.groups_rounded, label: 'خاتمة قرآن'),
    (icon: Icons.grid_view_rounded, label: 'المزيد'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: RedaColors.cardAlt,
        border: Border(
          top: BorderSide(color: RedaColors.gold.withValues(alpha: 0.18)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavItem(
                    icon: _items[i].icon,
                    label: _items[i].label,
                    selected: i == index,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? RedaColors.gold : RedaColors.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? RedaColors.gold.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
