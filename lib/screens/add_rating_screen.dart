import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../database/database_helper.dart';
import '../theme.dart';

const _flavours = ['Berry', 'Citrus', 'Stone fruit', 'Floral', 'Honey', 'Caramel', 'Chocolate', 'Nutty', 'Spice'];
const _grindNext = ['Grind finer', 'Grind coarser'];
const _timeNext = ['Brew shorter', 'Brew longer'];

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
  String? _grind; // null = same grind next time
  String? _time; // null = same time next time
  bool _favourite = false;
  final _notes = TextEditingController();
  String _beanName = '';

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
      _grind = _grindNext.where(next.contains).firstOrNull;
      _time = _timeNext.where(next.contains).firstOrNull;
      _favourite = r.favourite == 1;
      _notes.text = r.notes ?? '';
    }
    _loadBean();
  }

  Future<void> _loadBean() async {
    final beans = await DatabaseHelper.instance.getBeans();
    final bean = beans.where((b) => b.id == widget.brew.beanId).firstOrNull;
    if (mounted && bean != null) setState(() => _beanName = bean.name ?? bean.brand);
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
    final next = [?_grind, ?_time].join(' · ');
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
    // Keep flavours saved under older names visible.
    final flavours = [..._flavours, ..._flavourSet.where((f) => !_flavours.contains(f))];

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
            ],
          ),
          _label(c, 'Next time with this bean'),
          _nextRow(c, _grindNext, _grind, 'Same grind', (v) => setState(() => _grind = v)),
          const SizedBox(height: 8),
          _nextRow(c, _timeNext, _time, 'Same time', (v) => setState(() => _time = v)),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('You will see this tip the next time you log a brew with this bean.',
                style: TextStyle(color: c.muted, fontSize: 12)),
          ),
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
