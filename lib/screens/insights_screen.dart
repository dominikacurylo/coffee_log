import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../brew_stats.dart';
import '../database/database_helper.dart';
import '../insights.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../settings.dart';
import '../suggest.dart';
import '../theme.dart';
import '../widgets/next_brew_card.dart';
import 'bean_screen.dart';

// Insights tab: what scores best, per bean and per kind of bean, and what the last change did.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.onOpen});

  final Future<void> Function(Widget screen) onOpen;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  List<Bean> _beans = [];
  List<Brew> _brews = [];
  List<TasteRating> _ratings = [];
  Map<int, bool> _grinderDirection = {}; // brewId -> its grinder's own "higher = finer", where set

  // Which way "finer" goes for this brew: its grinder's setting, else the app-wide one.
  bool _higherIsFiner(Brew b) => _grinderDirection[b.id] ?? AppSettings.instance.higherIsFiner;
  bool _loading = true;
  bool _milk = false; // black coffee or milk drinks; never mixed
  bool _withFinished = false; // finished bags are left out unless switched on
  String? _method; // grind and recipes only compare within one method; null = the most rated one
  String _groupBy = 'Origin';
  int? _chartBean;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final beans = await DatabaseHelper.instance.getBeans();
    final brews = await DatabaseHelper.instance.getBrews();
    final ratings = await DatabaseHelper.instance.getTasteRatings();
    final grinderDirection = await DatabaseHelper.instance.getGrinderDirectionByBrew();
    if (!mounted) return;
    setState(() {
      _beans = beans;
      _brews = brews;
      _ratings = ratings;
      _grinderDirection = grinderDirection;
      _loading = false;
    });
  }

  Bean? _bean(int? id) => _beans.where((b) => b.id == id).firstOrNull;
  // Adds the roast date when two bags share a name (e.g. a coffee bought twice), so rows stay tellable apart.
  String _beanName(Bean b) {
    final twins = _beans.where((x) => x.title == b.title).length;
    final roasted = DateTime.tryParse(b.roastDate);
    return twins > 1 && roasted != null ? '${b.title} · ${DateFormat('d MMM').format(roasted)}' : b.title;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = context.pantry;
    final finishedIds = {for (final b in _beans) if (b.isFinished == 1) b.id};
    final brews = _withFinished ? _brews : _brews.where((b) => !finishedIds.contains(b.beanId)).toList();
    final skippedBags = finishedIds.where((id) => _brews.any((b) => b.beanId == id)).length;
    final kindRated = ratedBrews(brews, _ratings, milk: _milk);
    // Methods with rated brews, the most rated first.
    final count = <String, int>{};
    for (final r in kindRated) {
      count[r.brew.method] = (count[r.brew.method] ?? 0) + 1;
    }
    final methods = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
    final method = methods.contains(_method) ? _method : methods.firstOrNull;
    final rated = kindRated.where((r) => r.brew.method == method).toList();
    final kindCount = brews.where((b) => (b.withMilk == 1) == _milk && b.method == method).length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text('Insights', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 10),
          _kindSwitch(c),
          if (skippedBags > 0)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _withFinished
                        ? 'Counting ${skippedBags == 1 ? '1 finished bag' : '$skippedBags finished bags'} too.'
                        : '${skippedBags == 1 ? '1 finished bag is' : '$skippedBags finished bags are'} not counted.',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _withFinished = !_withFinished;
                    _chartBean = null;
                  }),
                  child: Text(_withFinished ? 'Leave them out' : 'Count them'),
                ),
              ],
            ),
          if (rated.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Text(
                _milk
                    ? 'No rated milk drinks yet. Switch on "With milk" when you log one, then rate it.'
                    : 'Rate a few brews and this page shows which beans, origins and recipes you like best.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 14),
              ),
            )
          else ...[
            const SizedBox(height: 10),
            _methodSwitch(c, methods, method!),
            ..._nextBrews(c, method),
            const SizedBox(height: 14),
            Row(children: [
              _tile(c, '$kindCount', kindCount == 1 ? 'brew' : 'brews'),
              const SizedBox(width: 8),
              _tile(c, '${rated.length}', 'rated'),
              const SizedBox(width: 8),
              _tile(c, (rated.fold<int>(0, (s, r) => s + r.score) / rated.length).toStringAsFixed(0), 'avg score'),
            ]),
            _section(context, 'Beans, best first'),
            ..._beanRanking(c, rated),
            _section(context, 'What you like'),
            _groupSwitch(c),
            const SizedBox(height: 8),
            ..._groupRows(c, rated),
            _section(context, 'Grind and score'),
            ..._grindSection(c, rated),
          ],
        ],
      ),
    );
  }

  Widget _kindSwitch(PantryColors c) {
    Widget tab(String label, bool milk) {
      final on = _milk == milk;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () => setState(() {
              _milk = milk;
              _chartBean = null;
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: on ? c.card : Colors.transparent, borderRadius: BorderRadius.circular(17)),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: on ? c.ink : c.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [tab('Black coffee', false), tab('With milk', true)]),
    );
  }

  Widget _methodSwitch(PantryColors c, List<String> methods, String selected) => Wrap(
        spacing: 8,
        children: [
          for (final m in methods)
            ChoiceChip(
              label: Text(m),
              selected: m == selected,
              showCheckmark: false,
              onSelected: (_) => setState(() {
                _method = m;
                _chartBean = null;
              }),
              selectedColor: c.accent,
              labelStyle: TextStyle(color: m == selected ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
            ),
        ],
      );

  // What to brew next with each bag on the shelf, for this method.
  List<Widget> _nextBrews(PantryColors c, String method) {
    final cards = <Widget>[
      for (final bag in _beans.where((b) => b.isFinished == 0))
        if (suggestNext([bag.id!, ...earlierBagIds(bag, _beans)], method, _brews, _ratings,
            higherIsFiner: _higherIsFiner) case final s?)
          NextBrewCard(
            suggestion: s,
            title: _beanName(bag),
            onBrew: () => widget.onOpen(brewFromSuggestion(s, bag.id!)),
          ),
    ];
    if (cards.isEmpty) return const [];
    return [_section(context, 'Your next brews'), ...cards];
  }

  Widget _tile(PantryColors c, String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(color: c.accent, fontSize: 24, fontWeight: FontWeight.w700)),
              Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ),
        ),
      );

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      );

  // A labelled bar on a 0-100 scale.
  Widget _barRow(PantryColors c, String label, double avg, int count, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
              Text(avg.toStringAsFixed(0), style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 15)),
              Text('  · $count rated', style: TextStyle(color: c.muted, fontSize: 12)),
              if (onTap != null) Icon(Icons.chevron_right, color: c.muted, size: 18),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: avg / 100, minHeight: 8, color: c.accent, backgroundColor: c.soft),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _beanRanking(PantryColors c, List<Rated> rated) {
    final groups = groupScores(rated, (b) => b.beanId?.toString());
    if (groups.isEmpty) return [Text('None of these brews has a bean.', style: TextStyle(color: c.muted))];
    return [
      for (final g in groups)
        if (_bean(int.parse(g.label)) case final bean?)
          _barRow(c, _beanName(bean), g.avg, g.count, onTap: () => widget.onOpen(BeanScreen(beanId: bean.id!))),
    ];
  }

  Widget _groupSwitch(PantryColors c) => Wrap(
        spacing: 8,
        children: [
          for (final g in const ['Origin', 'Process', 'Roast'])
            ChoiceChip(
              label: Text(g),
              selected: _groupBy == g,
              showCheckmark: false,
              onSelected: (_) => setState(() => _groupBy = g),
              selectedColor: c.accent,
              labelStyle: TextStyle(color: _groupBy == g ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
            ),
        ],
      );

  List<Widget> _groupRows(PantryColors c, List<Rated> rated) {
    String? keyOf(Brew b) {
      final bean = _bean(b.beanId);
      if (bean == null) return null;
      return switch (_groupBy) {
        'Origin' => bean.country,
        'Process' => bean.process,
        _ => bean.roastLevel == 'Unknown' ? null : bean.roastLevel,
      };
    }

    final groups = groupScores(rated, keyOf);
    if (groups.isEmpty) {
      return [
        Text('Add the ${_groupBy.toLowerCase()} to your beans (edit a bean) to compare them here.',
            style: TextStyle(color: c.muted, fontSize: 13)),
      ];
    }
    return [for (final g in groups) _barRow(c, g.label, g.avg, g.count)];
  }

  List<Widget> _grindSection(PantryColors c, List<Rated> rated) {
    final beanIds = {for (final r in rated) if (r.brew.beanId != null && _bean(r.brew.beanId) != null) r.brew.beanId!}.toList();
    if (beanIds.isEmpty) return [Text('Log brews with a bean to compare grind settings.', style: TextStyle(color: c.muted))];
    final selected = beanIds.contains(_chartBean) ? _chartBean! : beanIds.first;
    final mine = rated.where((r) => r.brew.beanId == selected).toList();
    final points = [
      for (final r in mine)
        if (parseGrind(r.brew.grindSetting) case final g?) (g, r.score.toDouble(), r.brew.date ?? DateTime(2000)),
    ];
    final change = lastChange(mine);

    return [
      if (beanIds.length > 1)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final id in beanIds)
              ChoiceChip(
                label: Text(_beanName(_bean(id)!)),
                selected: id == selected,
                showCheckmark: false,
                onSelected: (_) => setState(() => _chartBean = id),
                selectedColor: c.accent,
                labelStyle: TextStyle(color: id == selected ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
              ),
          ],
        )
      else
        Text(_beanName(_bean(selected)!), style: TextStyle(color: c.muted)),
      const SizedBox(height: 8),
      Container(
        height: 200,
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
        child: points.isEmpty
            ? Center(child: Text('Grind settings without numbers cannot be charted.', style: TextStyle(color: c.muted)))
            : Semantics(
                label: 'Score against grind setting, ${points.length} brews',
                child: CustomPaint(painter: _GrindChart(points, c), size: Size.infinite),
              ),
      ),
      if (points.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Ring = your latest brew, not the best one.', style: TextStyle(color: c.muted, fontSize: 12)),
        ),
      const SizedBox(height: 10),
      if (change != null) _changeCard(c, change) else Text('Rate two brews of this bean to see what a change did.', style: TextStyle(color: c.muted, fontSize: 13)),
    ];
  }

  Widget _changeCard(PantryColors c, Change ch) {
    final up = ch.delta > 0, same = ch.delta == 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(same ? Icons.trending_flat : (up ? Icons.trending_up : Icons.trending_down), color: up ? c.accent : c.muted, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LAST CHANGE', style: TextStyle(color: c.accent, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
                Text(ch.diffs.isEmpty ? 'Same recipe' : ch.diffs.join(' · '), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Score ${ch.before.score} → ${ch.after.score} (${up ? '+' : ''}${ch.delta})', style: TextStyle(color: c.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Score (0-100, vertical) against grind setting (horizontal). The newest brew gets a ring.
class _GrindChart extends CustomPainter {
  _GrindChart(this.points, this.c);
  final List<(double, double, DateTime)> points;
  final PantryColors c;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 22.0, pad = 14.0; // pad keeps edge dots off the axis labels
    final w = size.width - left - 2 * pad, h = size.height - bottom;
    var minX = points.map((p) => p.$1).reduce((a, b) => a < b ? a : b);
    var maxX = points.map((p) => p.$1).reduce((a, b) => a > b ? a : b);
    if (minX == maxX) {
      minX -= 1;
      maxX += 1;
    }
    double x(double g) => left + pad + (g - minX) / (maxX - minX) * w;
    double y(double s) => 8 + (h - 8) * (1 - s / 100); // 8 px headroom so a 100 dot isn't clipped

    final grid = Paint()
      ..color = c.line
      ..strokeWidth = 1;
    void label(String t, Offset at, {bool right = false}) {
      final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: c.muted, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, right ? at - Offset(tp.width, tp.height / 2) : at);
    }

    for (final s in [0.0, 50.0, 100.0]) {
      canvas.drawLine(Offset(left, y(s)), Offset(size.width, y(s)), grid);
      label(s.toInt().toString(), Offset(left - 6, y(s)), right: true);
    }
    String fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
    label('grind ${fmt(minX)}', Offset(left + pad - 6, h + 6));
    final maxLabel = TextPainter(text: TextSpan(text: fmt(maxX), style: TextStyle(color: c.muted, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
    maxLabel.paint(canvas, Offset(x(maxX) - maxLabel.width / 2, h + 6));

    final newest = points.reduce((a, b) => a.$3.isAfter(b.$3) ? a : b);
    final dot = Paint()..color = c.accent;
    for (final p in points) {
      canvas.drawCircle(Offset(x(p.$1), y(p.$2)), 6, dot);
    }
    canvas.drawCircle(
      Offset(x(newest.$1), y(newest.$2)),
      10,
      Paint()
        ..color = c.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_GrindChart old) => old.points != points || old.c != c;
}
