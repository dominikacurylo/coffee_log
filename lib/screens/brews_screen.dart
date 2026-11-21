import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../theme.dart';
import 'add_brew_screen.dart';
import 'add_rating_screen.dart';

// Brews tab: every brew in one searchable list, grouped by day.
class BrewsScreen extends StatefulWidget {
  const BrewsScreen({super.key, required this.onOpen});

  final Future<void> Function(Widget screen) onOpen;

  @override
  State<BrewsScreen> createState() => _BrewsScreenState();
}

class _BrewsScreenState extends State<BrewsScreen> {
  static const _methods = ['All', 'Filter', 'Espresso', 'Cold Brew'];

  final _search = TextEditingController();
  List<Bean> _beans = [];
  List<Brew> _brews = [];
  Map<int, int> _scoreOf = {};
  Map<int, List<String>> _equipmentOf = {};
  bool _loading = true;
  String _query = '';
  String _method = 'All';
  bool _topRated = false;
  bool _showFinished = false; // brews of finished bags are history, shown only on request

  Set<int?> get _finishedIds => {for (final b in _beans) if (b.isFinished == 1) b.id};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final beans = await DatabaseHelper.instance.getBeans();
    final brews = await DatabaseHelper.instance.getBrews();
    final ratings = await DatabaseHelper.instance.getTasteRatings();
    final equipment = await DatabaseHelper.instance.getEquipmentNamesByBrew();
    if (!mounted) return;
    setState(() {
      _beans = beans;
      _brews = brews;
      _scoreOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r.overallScore};
      _equipmentOf = equipment;
      _loading = false;
    });
  }

  String _beanName(Brew b) {
    final bean = _beans.where((x) => x.id == b.beanId).firstOrNull;
    return bean == null ? 'No bean' : (bean.name ?? bean.brand);
  }

  List<Brew> get _visible {
    final q = _query.trim().toLowerCase();
    final finished = _finishedIds;
    final list = _brews.where((b) {
      if (!_showFinished && finished.contains(b.beanId)) return false;
      final matchesMethod = _method == 'All' || b.method == _method;
      final matchesQuery = q.isEmpty || '${b.method} ${_beanName(b)}'.toLowerCase().contains(q);
      return matchesMethod && matchesQuery;
    }).toList();
    final epoch = DateTime(2000);
    list.sort((a, b) {
      if (_topRated) {
        // Unrated brews go last.
        final byScore = (_scoreOf[b.id] ?? -1).compareTo(_scoreOf[a.id] ?? -1);
        if (byScore != 0) return byScore;
      }
      return (b.date ?? epoch).compareTo(a.date ?? epoch);
    });
    return list;
  }

  String _dayLabel(DateTime? d) {
    if (d == null) return 'No date';
    final today = DateUtils.dateOnly(DateTime.now());
    final diff = today.difference(DateUtils.dateOnly(d)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEE d MMM').format(d);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = context.pantry;
    final visible = _visible;
    final finished = _finishedIds;
    final hasHistory = _brews.any((b) => finished.contains(b.beanId));

    // Day headers only make sense when the list is in date order.
    final rows = <Widget>[];
    String? lastDay;
    for (final b in visible) {
      final day = _dayLabel(b.date);
      if (!_topRated && day != lastDay) {
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Text(day.toUpperCase(),
              style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
        ));
        lastDay = day;
      }
      rows.add(_row(c, b, showDay: _topRated, finished: finished.contains(b.beanId)));
    }

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text('Brews', style: Theme.of(context).textTheme.headlineLarge)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('${visible.length} of ${_brews.length}', style: TextStyle(color: c.muted, fontSize: 12)),
                ),
                const SizedBox(width: 10),
                // Quick add, without going through the circle menu.
                IconButton.filledTonal(
                  tooltip: 'Log a brew',
                  icon: const Icon(Icons.add),
                  onPressed: () => widget.onOpen(const AddBrewScreen()),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search bean or method',
                prefixIcon: Icon(Icons.search, color: c.muted),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [
                for (final m in _methods) _pill(c, m, m == _method, () => setState(() => _method = m)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (hasHistory)
                  _pill(c, 'Finished bags', _showFinished, () => setState(() => _showFinished = !_showFinished)),
                const Spacer(),
                Text('Sorted by ', style: TextStyle(color: c.muted, fontSize: 12)),
                _pill(c, _topRated ? 'Top rated' : 'Newest', false, () => setState(() => _topRated = !_topRated)),
              ],
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _brews.isEmpty
                            ? 'No brews yet. Tap + to log your first one.'
                            : (!_showFinished && _brews.every((b) => finished.contains(b.beanId)))
                                ? 'All your brews are from finished bags. Tap "Finished bags" to see them.'
                                : 'No brews match your search.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.muted),
                      ),
                    ),
                  )
                : ListView(padding: const EdgeInsets.only(bottom: 40), children: rows),
          ),
        ],
      ),
    );
  }

  Widget _pill(PantryColors c, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? c.accent : c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? c.accent : c.line),
            ),
            child: Text(label,
                style: TextStyle(color: selected ? c.onAccent : c.ink, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  // A brew of a finished bag is greyed out and marked, so it is clear it's history.
  Widget _row(PantryColors c, Brew b, {required bool showDay, required bool finished}) {
    final score = _scoreOf[b.id];
    final time = b.date == null ? '' : DateFormat('HH:mm').format(b.date!);
    final when = showDay ? '${_dayLabel(b.date)} $time' : time;
    final equipment = _equipmentOf[b.id];
    final icon = switch (b.method) {
      'Espresso' => Icons.local_cafe_outlined,
      'Cold Brew' => Icons.ac_unit,
      _ => Icons.coffee_maker_outlined,
    };

    return InkWell(
      onTap: () => widget.onOpen(AddBrewScreen(existingBrew: b)),
      child: Opacity(
        opacity: finished ? 0.5 : 1,
          child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: c.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${brewTitle(b)} · ${_beanName(b)}${finished ? ' · finished bag' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    Text([brewSpec(b), if (when.isNotEmpty) when].join(' · '), style: TextStyle(color: c.muted, fontSize: 12)),
                    if (equipment != null)
                      Text(equipment.join(', '), style: TextStyle(color: c.accent, fontSize: 11.5)),
                  ],
                ),
              ),
              if (score != null)
                Text('$score', style: TextStyle(color: c.accent, fontSize: 17, fontWeight: FontWeight.w700)),
              IconButton(
                tooltip: 'Repeat this brew',
                icon: Icon(Icons.replay, color: c.muted, size: 20),
                onPressed: () => widget.onOpen(AddBrewScreen(existingBrew: b, isRepeat: true)),
              ),
              IconButton(
                tooltip: score == null ? 'Rate this brew' : 'Edit rating',
                icon: Icon(score == null ? Icons.star_border : Icons.star, color: c.accent, size: 20),
                onPressed: () async {
                  final rating = (await DatabaseHelper.instance.getTasteRatings()).where((r) => r.brewId == b.id).firstOrNull;
                  if (!mounted) return;
                  widget.onOpen(AddRatingScreen(brew: b, existingRating: rating));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
