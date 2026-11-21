import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../database/database_helper.dart';
import '../suggest.dart';
import '../theme.dart';
import '../widgets/add_text_dialog.dart';

const _flavours = ['Berry', 'Citrus', 'Stone fruit', 'Floral', 'Honey', 'Caramel', 'Chocolate', 'Nutty', 'Spice'];

class AddRatingScreen extends StatefulWidget {
  final Brew brew;
  final TasteRating? existingRating; // In case we want to edit a past rating

  const AddRatingScreen({super.key, required this.brew, this.existingRating});

  @override
  State<AddRatingScreen> createState() => _AddRatingScreenState();
}

class _AddRatingScreenState extends State<AddRatingScreen> {
  int _overall = 50;
  // Describe the cup (1-10). They never change the overall score.
  final Map<String, double> _taste = {'Acidity': 5, 'Sweetness': 5, 'Bitterness': 5, 'Body': 5, 'Strength': 5};
  final Set<String> _flavourSet = {};
  // "Next time" choice per row (grind, time, strength, temperature); null = keep it the same.
  final Map<List<String>, String?> _next = {grindNext: null, timeNext: null, strengthNext: null, tempNext: null};
  bool _favourite = false;
  final _notes = TextEditingController();
  String _beanName = '';
  List<String> _custom = []; // flavours the user added over time, most used first
  bool _showAllFlavours = false;
  bool _saving = false; // a second tap on Save must not add a second rating
  static const _customShown = 6; // keeps the list short after long use; the rest sit behind "+N more"

  @override
  void initState() {
    super.initState();
    final r = widget.existingRating;
    if (r != null) {
      _overall = r.overallScore.clamp(0, 100);
      _taste['Acidity'] = (r.acidity ?? 5).toDouble();
      _taste['Sweetness'] = (r.sweetness ?? 5).toDouble();
      _taste['Bitterness'] = (r.bitterness ?? 5).toDouble();
      _taste['Body'] = (r.body ?? 5).toDouble();
      _taste['Strength'] = (r.strength ?? 5).toDouble();
      _flavourSet.addAll((r.flavorTaste ?? '').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty));
      final next = r.nextTime ?? '';
      for (final row in _next.keys) {
        _next[row] = row.where(next.contains).firstOrNull;
      }
      _favourite = r.favourite == 1;
      _notes.text = r.notes ?? '';
    }
    _loadBean();
  }

  Future<void> _loadBean() async {
    final beans = await DatabaseHelper.instance.getBeans();
    final ratings = await DatabaseHelper.instance.getTasteRatings();
    final bean = beans.where((b) => b.id == widget.brew.beanId).firstOrNull;
    if (!mounted) return;
    setState(() {
      if (bean != null) _beanName = bean.name ?? bean.brand;
      _custom = customFlavours(ratings, _flavours);
    });
  }

  Future<void> _addFlavour() async {
    final name = await showAddTextDialog(context, title: 'Add a flavour', hint: 'e.g. Black tea, Lychee');
    if (name == null || !mounted) return;
    // Reuse an existing flavour that only differs in capitals ("berry" -> "Berry").
    final existing = [..._flavours, ..._custom, ..._flavourSet].where((f) => f.toLowerCase() == name.toLowerCase()).firstOrNull;
    setState(() {
      final chosen = existing ?? name;
      if (existing == null) _custom.insert(0, chosen);
      _flavourSet.add(chosen);
    });
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.brew.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cannot rate an unsaved brew')));
      return;
    }
    if (_saving) return;
    _saving = true;
    final next = [
      for (final e in _next.entries)
        if (e.key != tempNext || widget.brew.method == 'Filter') ?e.value,
    ].join(' · ');
    final r = widget.existingRating;
    final rating = TasteRating(
      id: r?.id,
      brewId: widget.brew.id!,
      overallScore: _overall,
      acidity: _taste['Acidity']!.round(),
      sweetness: _taste['Sweetness']!.round(),
      bitterness: _taste['Bitterness']!.round(),
      body: _taste['Body']!.round(),
      strength: _taste['Strength']!.round(),
      flavorTaste: _flavourSet.isEmpty ? null : _flavourSet.join(', '),
      nextTime: next.isEmpty ? null : next,
      favourite: _favourite ? 1 : 0,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      // Not edited here; kept so saving never erases them. Milk now lives on the brew itself.
      milk: r?.milk,
      aftertaste: r?.aftertaste,
    );
    if (r == null) {
      await DatabaseHelper.instance.insertTasteRating(rating);
    } else {
      await DatabaseHelper.instance.updateTasteRating(rating);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    final b = widget.brew;
    final summary = [
      brewTitle(b),
      if (_beanName.isNotEmpty) _beanName,
      brewSpec(b),
      if (b.date != null) DateFormat('EEE d MMM').format(b.date!),
    ].join(' · ');
    // Built-ins, then the user's own (most used first, capped), then anything selected that would be hidden.
    final shownCustom = _showAllFlavours ? _custom : _custom.take(_customShown).toList();
    final hiddenCount = _custom.length - shownCustom.length;
    final flavours = [
      ..._flavours,
      ...shownCustom,
      ..._flavourSet.where((f) => !_flavours.contains(f) && !shownCustom.contains(f)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Rate it')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Text(summary, style: TextStyle(color: c.muted, fontSize: 13)),
          _label(c, 'Your overall score'),
          Center(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$_overall', style: Theme.of(context).textTheme.headlineLarge!.copyWith(fontSize: 60, color: c.accent)),
                TextSpan(text: ' / 100', style: TextStyle(color: c.muted, fontSize: 16)),
              ]),
            ),
          ),
          Center(child: Text('Your call. Nothing below changes it.', style: TextStyle(color: c.muted, fontSize: 12.5))),
          Row(
            children: [
              IconButton(
                tooltip: 'One point lower',
                icon: const Icon(Icons.remove),
                onPressed: _overall > 0 ? () => setState(() => _overall--) : null,
              ),
              Expanded(
                child: Slider(
                  value: _overall.toDouble(),
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: '$_overall',
                  onChanged: (v) => setState(() => _overall = v.round()),
                ),
              ),
              IconButton(
                tooltip: 'One point higher',
                icon: const Icon(Icons.add),
                onPressed: _overall < 100 ? () => setState(() => _overall++) : null,
              ),
            ],
          ),
          _label(c, 'What did the cup taste like?'),
          _card(
            c,
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('These only describe the cup. More bitterness is not worse if you like it.',
                      style: TextStyle(color: c.muted, fontSize: 12.5)),
                  for (final key in _taste.keys) _tasteRow(c, key),
                ],
              ),
            ),
          ),
          _label(c, 'Flavours'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in flavours)
                FilterChip(
                  label: Text(f),
                  selected: _flavourSet.contains(f),
                  onSelected: (on) => setState(() => on ? _flavourSet.add(f) : _flavourSet.remove(f)),
                ),
              if (hiddenCount > 0)
                ActionChip(label: Text('+$hiddenCount more'), onPressed: () => setState(() => _showAllFlavours = true)),
              if (_showAllFlavours && _custom.length > _customShown)
                ActionChip(label: const Text('Show fewer'), onPressed: () => setState(() => _showAllFlavours = false)),
              ActionChip(
                avatar: Icon(Icons.add, size: 18, color: c.accent),
                label: const Text('Add flavour'),
                onPressed: _addFlavour,
              ),
            ],
          ),
          _label(c, 'Next time with this bean'),
          for (final (row, same) in [
            (grindNext, 'Same grind'),
            (timeNext, 'Same time'),
            (strengthNext, 'Same strength'),
            if (b.method == 'Filter') (tempNext, 'Same temp'),
          ]) ...[
            _nextRow(c, row, _next[row], same, (v) => setState(() => _next[row] = v)),
            const SizedBox(height: 8),
          ],
          Text('Your next brew of this coffee is worked out from this. "Same" means keep it.',
              style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 12),
          _card(
            c,
            SwitchListTile(
              title: const Text('One of my favourites'),
              value: _favourite,
              onChanged: (v) => setState(() => _favourite = v),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes', hintText: 'Anything worth remembering'),
          ),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _save, child: Text(widget.existingRating == null ? 'Save rating' : 'Save changes')),
        ],
      ),
    );
  }

  Widget _tasteRow(PantryColors c, String key) {
    final v = _taste[key]!;
    return Row(
      children: [
        SizedBox(width: 84, child: Text(key, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        Expanded(
          child: Slider(
            value: v,
            min: 1,
            max: 10,
            divisions: 9,
            semanticFormatterCallback: (x) => '$key ${x.round()} of 10',
            onChanged: (x) => setState(() => _taste[key] = x),
          ),
        ),
        SizedBox(width: 22, child: Text('${v.round()}', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700))),
      ],
    );
  }

  // Three choices: the two options with "same" in the middle (stored as nothing).
  Widget _nextRow(PantryColors c, List<String> options, String? selected, String same, ValueChanged<String?> onChanged) {
    Widget chip(String label, String? value) => ChoiceChip(
          label: Text(label),
          selected: selected == value,
          showCheckmark: false,
          onSelected: (_) => onChanged(value),
          selectedColor: c.accent,
          labelStyle: TextStyle(color: selected == value ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
        );
    return Wrap(spacing: 8, runSpacing: 8, children: [chip(options[0], options[0]), chip(same, null), chip(options[1], options[1])]);
  }

  Widget _label(PantryColors c, String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );

  Widget _card(PantryColors c, Widget child) => Material(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}
