import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../models/brew.dart';
import '../models/bean.dart';
import '../models/equipment.dart';
import '../models/taste_rating.dart';
import '../database/database_helper.dart';
import '../settings.dart';
import '../theme.dart';

const _methodPhoto = {
  'Filter': 'assets/images/method_filter.jpg',
  'Espresso': 'assets/images/method_espresso.jpg',
  'Cold Brew': 'assets/images/method_cold.jpg',
};

class AddBrewScreen extends StatefulWidget {
  final Brew? existingBrew;
  final bool isRepeat;
  final int? beanId; // pre-selects a bean for a new brew
  final String? tip; // shown at the top instead of the usual tip, e.g. what a suggestion changed
  const AddBrewScreen({super.key, this.existingBrew, this.isRepeat = false, this.beanId, this.tip});

  @override
  State<AddBrewScreen> createState() => _AddBrewScreenState();
}

class _AddBrewScreenState extends State<AddBrewScreen> {
  final _grind = TextEditingController();
  final _coffee = TextEditingController();
  final _water = TextEditingController(); // water for filter / cold brew
  final _yield = TextEditingController(); // drink weight for espresso
  final _temp = TextEditingController();
  final _time = TextEditingController(); // m:ss, or hours for cold brew
  final _notes = TextEditingController();

  DateTime _date = DateTime.now();
  bool _loading = true;
  String _method = AppSettings.instance.defaultMethod; // an existing brew overrides it below
  bool _withMilk = false;
  int? _beanId;
  List<Bean> _beans = [];
  List<Brew> _allBrews = []; // for the "next time" tip
  List<TasteRating> _ratings = [];
  List<Equipment> _equipment = [];
  final Set<int> _equipmentIds = {};
  Timer? _timer;
  int _elapsed = 0;
  bool _saving = false; // a second tap on Save must not log the brew twice

  bool get _isNew => widget.existingBrew == null || widget.isRepeat;
  bool get _cold => _method == 'Cold Brew';
  TextEditingController get _out => _method == 'Espresso' ? _yield : _water;

  @override
  void initState() {
    super.initState();
    _beanId = widget.beanId;
    final b = widget.existingBrew;
    if (b != null) {
      _method = b.method;
      _beanId = widget.beanId ?? b.beanId; // a recipe from an earlier bag is logged to the bag given
      _withMilk = b.withMilk == 1;
      _grind.text = b.grindSetting;
      _coffee.text = _fmt(b.coffeeGrams);
      _water.text = _fmt(b.waterGrams);
      _yield.text = _fmt(b.yieldGrams);
      _temp.text = _fmt(b.waterTemp);
      if (b.brewTimeSeconds != null) {
        _time.text = b.method == 'Cold Brew' ? _fmt(b.brewTimeSeconds! / 3600) : formatBrewTime(b.brewTimeSeconds!);
      }
      _date = widget.isRepeat ? DateTime.now() : (b.date ?? DateTime.now());
      _notes.text = b.notes ?? ''; // a repeat keeps them too: they usually hold the pour schedule
    }
    for (final c in [_coffee, _water, _yield]) {
      c.addListener(() => setState(() {})); // keeps the ratio line live
    }
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_grind, _coffee, _water, _yield, _temp, _time, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final beans = await DatabaseHelper.instance.getBeans();
    final brews = await DatabaseHelper.instance.getBrews();
    final ratings = await DatabaseHelper.instance.getTasteRatings();
    final equipment = await DatabaseHelper.instance.getEquipment();
    final brewId = widget.existingBrew?.id;
    final linked = brewId == null ? <int>[] : await DatabaseHelper.instance.getEquipmentIdsForBrew(brewId);
    if (!mounted) return;
    setState(() {
      _beans = beans;
      _allBrews = brews;
      _ratings = ratings;
      _equipment = equipment;
      _equipmentIds.addAll(linked);
      // Repeating a brew of a bag that was bought again goes to the newest bag, not the finished one.
      if (widget.isRepeat && widget.beanId == null) _beanId = currentBagId(_beanId, beans);
      if (_beanId != null && !beans.any((b) => b.id == _beanId)) _beanId = null; // bean was deleted
      _loading = false;
    });
  }

  // "18" instead of "18.0"; empty for null.
  static String _fmt(double? v) {
    if (v == null) return '';
    final r = (v * 10).round() / 10;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  // Accepts "18,5" as well as "18.5" (many phone keyboards type a comma). "NaN", "1e400" and
  // negative numbers count as empty: they would crash rounding or make no sense as an amount.
  double? _num(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    return v != null && v.isFinite && v >= 0 && v < 100000 ? v : null;
  }

  void _step(TextEditingController c, double by) {
    final v = ((_num(c) ?? 0) + by).clamp(0, 9999).toDouble();
    c.text = _fmt(v);
  }

  void _toggleTimer() {
    if (_timer != null) {
      setState(() {
        _timer!.cancel();
        _timer = null;
      });
      return;
    }
    // Counts from zero and writes into the time field; the field stays editable by hand.
    setState(() {
      _elapsed = 0;
      _time.text = formatBrewTime(0);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() {
          _elapsed++;
          _time.text = formatBrewTime(_elapsed);
        });
      });
    });
  }

  Future<void> _pickBean() async {
    final c = context.pantry;
    // Only bags you still have. A finished bag shows only when this brew already belongs to it
    // (editing an old brew), so opening the list doesn't lose it.
    final shelf = _beans.where((b) => b.isFinished == 0).toList();
    final finished = _beans.where((b) => b.isFinished == 1 && b.id == _beanId).toList();
    // -1 means "no bean"; null means the sheet was dismissed.
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: c.bg,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final b in [...shelf, ...finished])
              ListTile(
                leading: const CircleAvatar(backgroundImage: AssetImage('assets/images/bean_placeholder.jpg')),
                title: Text(b.title),
                subtitle: Text([
                  ?b.roastLabel,
                  'roasted ${_shortDate(b.roastDate)}',
                  if (b.isFinished == 1) 'finished bag',
                ].join(' · ')),
                trailing: b.id == _beanId ? Icon(Icons.check, color: c.accent) : null,
                onTap: () => Navigator.pop(ctx, b.id),
              ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.block)),
              title: const Text('No bean'),
              trailing: _beanId == null ? Icon(Icons.check, color: c.accent) : null,
              onTap: () => Navigator.pop(ctx, -1),
            ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _beanId = picked == -1 ? null : picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (time == null || !mounted) return;
    var picked = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    // A brew "later today" would count as the newest one and confuse the last-change card.
    if (picked.isAfter(DateTime.now())) {
      picked = DateTime.now();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That time is still to come, so it is set to now')));
    }
    setState(() => _date = picked);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete brew?'),
        content: const Text('This brew and its rating will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteBrew(widget.existingBrew!.id!);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    void tell(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    final grind = _grind.text.trim().replaceAll(',', '.');
    if (grind.isEmpty) return tell('Please enter a grind setting');
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(grind)) return tell('Grind setting should be a number, e.g. 14 or 7.4');

    int? seconds;
    if (_time.text.trim().isNotEmpty) {
      if (_cold) {
        final hours = _num(_time);
        if (hours == null) return tell('Brew time should be a number of hours, e.g. 12');
        seconds = (hours * 3600).round();
      } else {
        seconds = parseBrewTime(_time.text);
        if (seconds == null) return tell('Brew time should look like 2:45');
      }
    }
    if (_saving) return;
    _saving = true;
    _timer?.cancel();

    final brew = Brew(
      id: _isNew ? null : widget.existingBrew!.id,
      method: _method,
      beanId: _beanId,
      date: _date,
      grindSetting: grind,
      coffeeGrams: _num(_coffee),
      // Only the output field that belongs to the method is saved.
      waterGrams: _method == 'Espresso' ? null : _num(_water),
      yieldGrams: _method == 'Espresso' ? _num(_yield) : null,
      waterTemp: _method == 'Filter' ? _num(_temp) : null,
      brewTimeSeconds: seconds,
      withMilk: _withMilk ? 1 : 0,
      waterType: widget.existingBrew?.waterType, // no input field yet; kept so editing does not erase it
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    final int id;
    if (_isNew) {
      id = await DatabaseHelper.instance.insertBrew(brew);
    } else {
      await DatabaseHelper.instance.updateBrew(brew);
      id = brew.id!;
    }
    await DatabaseHelper.instance.setBrewEquipment(id, _equipmentIds);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Log a brew' : 'Edit brew'),
        actions: [
          if (!_isNew) IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete brew', onPressed: _confirmDelete),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _beanCard(c),
                if (_isNew) ..._tip(c),
                _label(c, 'Method'),
                Row(children: [
                  for (final m in brewMethods) ...[
                    Expanded(child: _methodTile(c, m)),
                    if (m != brewMethods.last) const SizedBox(width: 8),
                  ],
                ]),
                ..._roastWarning(c),
                const SizedBox(height: 10),
                _card(
                  c,
                  SwitchListTile(
                    title: const Text('With milk'),
                    subtitle: const Text('Cappuccino, flat white, iced latte. Rated apart from black coffee.'),
                    value: _withMilk,
                    onChanged: (v) => setState(() => _withMilk = v),
                  ),
                ),
                _label(c, 'Recipe'),
                _amount('Coffee', _coffee, 0.5),
                _amount(_method == 'Espresso' ? 'Drink weight' : 'Water', _out, _method == 'Espresso' ? 0.5 : 5),
                _ratioLine(c),
                const SizedBox(height: 6),
                TextField(
                  controller: _grind,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))], // numbers only
                  decoration: const InputDecoration(labelText: 'Grind setting *', hintText: 'e.g. 14 or 7.4'),
                ),
                const SizedBox(height: 10),
                if (_method == 'Filter') ...[
                  _amount('Water temperature', _temp, 1, unit: '°C'),
                ],
                _timeField(c),
                _label(c, 'More'),
                _card(
                  c,
                  ListTile(
                    title: const Text('Date and time'),
                    subtitle: Text(DateFormat('EEE d MMM, HH:mm').format(_date)),
                    trailing: Icon(Icons.calendar_today, color: c.accent),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Notes', hintText: 'Pour schedule, water, anything to remember'),
                ),
                if (_equipment.isNotEmpty) ...[
                  _label(c, 'Equipment used'),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Tap everything you used for this brew.', style: TextStyle(color: c.muted, fontSize: 12.5)),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Type first, so "Grinder · Coffedesk 009MD2" is recognisable without remembering model names.
                      for (final e in [..._equipment]..sort((a, b) => a.type.compareTo(b.type)))
                        FilterChip(
                          avatar: Icon(_equipmentIcon(e.type), size: 18, color: c.accent),
                          label: Text.rich(TextSpan(children: [
                            TextSpan(text: '${e.type} · ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: '${e.brand} ${e.name}'),
                          ])),
                          selected: _equipmentIds.contains(e.id),
                          onSelected: (on) => setState(() => on ? _equipmentIds.add(e.id!) : _equipmentIds.remove(e.id)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(onPressed: _save, child: Text(_isNew ? 'Save brew' : 'Save changes')),
              ],
            ),
    );
  }

  Widget _beanCard(PantryColors c) {
    final bean = _beans.where((b) => b.id == _beanId).firstOrNull;
    final days = bean == null ? null : daysSinceRoast(bean.roastDate, DateTime.now());
    return _card(
      c,
      ListTile(
        contentPadding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: bean == null
              ? Container(width: 48, height: 48, color: c.soft, child: Icon(Icons.local_mall_outlined, color: c.muted))
              : Image.asset('assets/images/bean_placeholder.jpg', width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 150),
        ),
        title: Text(bean == null ? 'No bean' : bean.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          bean == null
              ? 'Pick one to file this brew under it'
              : [
                  ?bean.roastLabel,
                  if (days != null && days >= 0) 'roasted $days ${days == 1 ? 'day' : 'days'} ago · ${roastStage(days)}',
                ].join(' · '),
        ),
        trailing: TextButton(onPressed: _pickBean, child: const Text('Change')),
        onTap: _pickBean,
      ),
    );
  }

  static String _shortDate(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? '?' : DateFormat('d MMM').format(d);
  }

  // Red note under the methods when the bag's roast is meant for another method.
  List<Widget> _roastWarning(PantryColors c) {
    final bean = _beans.where((b) => b.id == _beanId).firstOrNull;
    final warning = bean == null ? null : roastWarning(bean.roastLevel, _method);
    if (warning == null) return const [];
    final scheme = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(warning, style: TextStyle(color: scheme.onErrorContainer, fontSize: 12.5))),
        ]),
      ),
    ];
  }

  IconData _equipmentIcon(String type) => switch (type) {
        'Grinder' => Icons.grain,
        'Brewer' => Icons.coffee_maker_outlined,
        'Kettle' => Icons.water_drop_outlined,
        'Scale' => Icons.scale_outlined,
        _ => Icons.build_outlined,
      };

  // The note left when this bean was last rated, e.g. "Grind finer".
  List<Widget> _tip(PantryColors c) {
    if (widget.tip != null) return _tipBox(c, widget.tip!);
    var note = lastNextTime(_beanId, _allBrews, _ratings);
    final bean = _beans.where((b) => b.id == _beanId).firstOrNull;
    if (note == null && bean != null && !_allBrews.any((x) => x.beanId == bean.id)) {
      // A new bag of a coffee you bought before: start from what worked last time.
      final best = earlierBagsStats(bean, _beans, _allBrews, _ratings);
      if (best.best != null) {
        final grind = best.best!.grindSetting.isEmpty ? '' : 'grind ${best.best!.grindSetting} · ';
        note = '$grind${brewSpec(best.best!)} (${best.bestScore}/100)';
        return _tipBox(c, 'Best from earlier bags: $note');
      }
    }
    if (note == null) return const [];
    return _tipBox(c, 'Last time you noted: $note');
  }

  List<Widget> _tipBox(PantryColors c, String text) {
    return [
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Icon(Icons.lightbulb_outline, color: c.accent, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    ];
  }

  Widget _methodTile(PantryColors c, String m) {
    final on = m == _method;
    return Semantics(
      button: true,
      selected: on,
      label: m,
      child: GestureDetector(
        onTap: () => setState(() {
          final wasCold = _cold;
          _method = m;
          if (_timer != null) _toggleTimer(); // a running timer doesn't belong to the new method
          // Cold brew time is in hours, the others in m:ss: "3:00" can't carry over, so start empty.
          if (wasCold != _cold) _time.clear();
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? c.accent : Colors.transparent, width: 3),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(_methodPhoto[m]!, fit: BoxFit.cover, cacheWidth: 300),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xB3000000)],
                      stops: [0.35, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  bottom: 6,
                  child: Text(m, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // A number field with − / + buttons; typing is always allowed.
  Widget _amount(String label, TextEditingController ctrl, double step, {String unit = 'g'}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: label, suffixText: unit),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(tooltip: 'Less $label', icon: const Icon(Icons.remove), onPressed: () => _step(ctrl, -step)),
          IconButton.filled(tooltip: 'More $label', icon: const Icon(Icons.add), onPressed: () => _step(ctrl, step)),
        ],
      ),
    );
  }

  // Shows the ratio of what was entered; offers the usual ratio but never changes numbers by itself.
  Widget _ratioLine(PantryColors c) {
    final coffee = _num(_coffee), out = _num(_out), usual = AppSettings.instance.ratio(_method); // set in Settings; only offered, never applied
    final ratio = (coffee != null && coffee > 0 && out != null) ? out / coffee : null;
    return Row(
      children: [
        Text('Ratio ', style: TextStyle(color: c.muted)),
        Text(ratio == null ? '–' : '1 : ${_fmt(ratio)}', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 16)),
        const Spacer(),
        if (coffee != null && coffee > 0)
          TextButton(
            onPressed: () => _out.text = _fmt(coffee * usual),
            child: Text('Use 1:${_fmt(usual)} → ${_fmt(coffee * usual)} g'),
          ),
      ],
    );
  }

  Widget _timeField(PantryColors c) {
    if (_cold) {
      return _amount('Brew time', _time, 1, unit: 'hours');
    }
    final running = _timer != null;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _time,
            readOnly: running, // typing is allowed again as soon as the timer stops
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(labelText: 'Brew time', hintText: 'm:ss, e.g. 2:45'),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: running ? c.accent : c.soft,
            foregroundColor: running ? c.onAccent : c.ink,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          onPressed: _toggleTimer,
          icon: Icon(running ? Icons.stop : Icons.timer_outlined),
          label: Text(running ? 'Stop' : 'Timer'),
        ),
      ],
    );
  }

  Widget _label(PantryColors c, String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );

  Widget _card(PantryColors c, Widget child) => Material(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}
