import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../theme.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';
import 'brews_screen.dart';
import 'equipment_screen.dart';
import 'pantry_screen.dart';
import 'insights_screen.dart';
import 'tools_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> with SingleTickerProviderStateMixin {
  int _tab = 0; // 0 Pantry, 1 Brews, 2 Insights, 3 Tools
  int _reload = 0; // bumped after a pushed screen closes, so the visible tab reloads its data
  late final AnimationController _menu = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  static const _barHeight = 64.0;

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  // Every screen opened from the menu or a tab comes back through here.
  Future<void> _open(Widget screen) async {
    _menu.reverse();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() => _reload++);
  }

  Future<void> _repeatLast() async {
    final brews = await DatabaseHelper.instance.getBrews();
    if (!mounted) return;
    if (brews.isEmpty) {
      _menu.reverse();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No brews yet to repeat')));
      return;
    }
    brews.sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
    _open(AddBrewScreen(existingBrew: brews.first, isRepeat: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    final inset = MediaQuery.paddingOf(context).bottom;
    final width = MediaQuery.sizeOf(context).width;
    final fabCenterFromBottom = inset + 30 + 29;

    final screens = [
      PantryScreen(key: ValueKey('pantry$_reload'), onOpen: _open),
      BrewsScreen(key: ValueKey('brews$_reload'), onOpen: _open),
      InsightsScreen(key: ValueKey('insights$_reload'), onOpen: _open),
      ToolsScreen(onOpen: _open),
    ];

    // Label, icon, action, and offset from the + button (arc above it).
    final actions = <(String, IconData, VoidCallback, Offset)>[
      // Left to right: add a bean, log a brew, repeat the last one (the order you'd use them in).
      ('Add bean', Icons.local_mall_outlined, () => _open(const AddBeanScreen()), const Offset(-105, 34)),
      ('Log brew', Icons.local_cafe_outlined, () => _open(const AddBrewScreen()), const Offset(-65, 89)),
      ('Repeat last', Icons.replay, _repeatLast, const Offset(0, 110)),
      ('Timer', Icons.timer_outlined, () => setState(() { _tab = 3; _menu.reverse(); }), const Offset(65, 89)),
      ('Equipment', Icons.coffee_maker_outlined, () => _open(const EquipmentScreen()), const Offset(105, 34)),
    ];

    return Scaffold(
      body: Stack(
        fit: StackFit.expand, // every child is positioned, so without this the stack shrinks to 0x0
        children: [
          Positioned.fill(bottom: _barHeight + inset, child: screens[_tab]),
          Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar(c, inset)),
          // Blurred backdrop while the menu is open; tap it to close.
          AnimatedBuilder(
            animation: _menu,
            builder: (context, _) {
              final v = _menu.value;
              if (v == 0) return const SizedBox.shrink();
              return Positioned.fill(
                child: GestureDetector(
                  onTap: _menu.reverse,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5 * v, sigmaY: 5 * v),
                    child: ColoredBox(color: c.bg.withValues(alpha: 0.6 * v)),
                  ),
                ),
              );
            },
          ),
          for (final (i, a) in actions.indexed)
            AnimatedBuilder(
              animation: _menu,
              builder: (context, child) {
                // Stagger the bubbles slightly so they fan out one after another.
                final t = Curves.easeOutBack.transform(((_menu.value - i * 0.06) / 0.76).clamp(0.0, 1.0));
                if (_menu.value == 0) return const SizedBox.shrink();
                return Positioned(
                  left: width / 2 - 23 + a.$4.dx * t,
                  bottom: fabCenterFromBottom - 23 + a.$4.dy * t,
                  child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
                );
              },
              child: _bubble(c, a.$1, a.$2, a.$3),
            ),
          Positioned(
            left: width / 2 - 29,
            bottom: inset + 30,
            child: Semantics(
              button: true,
              label: 'Quick actions',
              child: GestureDetector(
                onTap: () => _menu.isDismissed ? _menu.forward() : _menu.reverse(),
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.bg, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 5))],
                  ),
                  child: RotationTransition(
                    turns: Tween(begin: 0.0, end: 0.125).animate(CurvedAnimation(parent: _menu, curve: Curves.easeOutBack)),
                    child: Icon(Icons.add, color: c.onAccent, size: 28),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(PantryColors c, String label, IconData icon, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        // The label hangs below the circle without changing its size, so the circle sits exactly on the arc.
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: c.card,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: Icon(icon, color: c.accent),
            ),
            Positioned(
              top: 50,
              left: -24,
              right: -24,
              child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.ink)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(PantryColors c, double inset) {
    Widget item(int tab, IconData icon, String label) {
      final on = _tab == tab;
      final color = on ? c.accent : c.muted;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: InkResponse(
            onTap: () => setState(() {
              _tab = tab;
              _menu.reverse();
            }),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: _barHeight + inset,
      padding: EdgeInsets.only(bottom: inset),
      decoration: BoxDecoration(
        color: c.nav,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: Row(
        children: [
          item(0, Icons.kitchen_outlined, 'Pantry'),
          item(1, Icons.format_list_bulleted, 'Brews'),
          const SizedBox(width: 70), // room for the + button
          item(2, Icons.bar_chart, 'Insights'),
          item(3, Icons.timer_outlined, 'Tools'),
        ],
      ),
    );
  }
}
