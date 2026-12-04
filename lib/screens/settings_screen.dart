import 'package:flutter/material.dart';
import '../backup_actions.dart';
import '../settings.dart';
import '../theme.dart';
import 'equipment_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppSettings.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      // Rebuilds on every change, so the choices (and the theme) update as you tap.
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final c = context.pantry;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              _label(c, 'Look'),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_outlined)),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                ],
                selected: {s.themeMode},
                onSelectionChanged: (v) => s.themeMode = v.first,
              ),
              _hint(c, 'System follows your phone\'s light/dark setting.'),
              _label(c, 'Grinder (default)'),
              _card(
                c,
                RadioGroup<bool>(
                  groupValue: s.higherIsFiner,
                  onChanged: (v) => s.higherIsFiner = v ?? false,
                  child: const Column(children: [
                    RadioListTile(value: false, title: Text('Lower number = finer'), subtitle: Text('Most grinders. Finer: 7.4 → 7.2')),
                    RadioListTile(value: true, title: Text('Higher number = finer'), subtitle: Text('Finer: 7.4 → 7.6')),
                  ]),
                ),
              ),
              _hint(c, 'Used by Next brew suggestions. A grinder in My equipment can count its own way; brews made with it follow that.'),
              _label(c, 'New brews start on'),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in brewMethods)
                    ChoiceChip(
                      label: Text(m),
                      selected: s.defaultMethod == m,
                      showCheckmark: false,
                      onSelected: (_) => s.defaultMethod = m,
                      selectedColor: c.accent,
                      labelStyle: TextStyle(color: s.defaultMethod == m ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
                    ),
                ],
              ),
              _label(c, 'Usual ratios'),
              _card(c, Column(children: [for (final m in brewMethods) _ratioRow(c, s, m)])),
              _hint(c, 'Offered by the "Use 1:x" button when you log a brew. Never applied by itself.'),
              _label(c, 'Your data'),
              _card(
                c,
                Column(children: [
                  ListTile(
                    leading: Icon(Icons.save_alt, color: c.accent),
                    title: const Text('Save a backup'),
                    subtitle: const Text('Bags, brews, ratings, equipment, photos and settings in one file'),
                    onTap: () => exportBackup(context),
                  ),
                  ListTile(
                    leading: Icon(Icons.settings_backup_restore, color: c.accent),
                    title: const Text('Restore from a backup'),
                    subtitle: const Text('Replaces everything in the app with the backup'),
                    onTap: () => restoreBackup(context),
                  ),
                  ListTile(
                    leading: Icon(Icons.table_chart_outlined, color: c.accent),
                    title: const Text('Save brews as a spreadsheet'),
                    subtitle: const Text('CSV for Excel or Google Sheets (not for restoring)'),
                    onTap: () => exportCsv(context),
                  ),
                ]),
              ),
              _hint(c, 'Keep a backup somewhere safe (Drive, e-mail) before changing phones.'),
              _label(c, 'More'),
              _card(
                c,
                Column(children: [
                  ListTile(
                    leading: Icon(Icons.coffee_maker_outlined, color: c.accent),
                    title: const Text('My equipment'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EquipmentScreen())),
                  ),
                  ListTile(
                    leading: Icon(Icons.description_outlined, color: c.accent),
                    title: const Text('Licences'),
                    subtitle: const Text('Fonts and open-source packages'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showLicensePage(context: context, applicationName: 'CoffeeLog'),
                  ),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }

  // "Filter   1 : 16   − +", in steps of 0.5 (0.25 for espresso).
  Widget _ratioRow(PantryColors c, AppSettings s, String method) {
    final (min, max) = ratioLimits[method]!;
    final step = method == 'Espresso' ? 0.25 : 0.5;
    final v = s.ratio(method);
    String fmt(double x) => x == x.roundToDouble() ? x.toInt().toString() : x.toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(children: [
        Expanded(child: Text(method, style: const TextStyle(fontWeight: FontWeight.w700))),
        Text('1 : ${fmt(v)}', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Lower $method ratio',
          icon: const Icon(Icons.remove),
          onPressed: v - step >= min - 0.001 ? () => s.setRatio(method, v - step) : null,
        ),
        IconButton(
          tooltip: 'Higher $method ratio',
          icon: const Icon(Icons.add),
          onPressed: v + step <= max + 0.001 ? () => s.setRatio(method, v + step) : null,
        ),
      ]),
    );
  }

  Widget _label(PantryColors c, String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );

  Widget _hint(PantryColors c, String text) =>
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(text, style: TextStyle(color: c.muted, fontSize: 12)));

  Widget _card(PantryColors c, Widget child) => Material(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}
