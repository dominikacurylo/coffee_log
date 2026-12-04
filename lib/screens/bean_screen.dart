import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../settings.dart';
import '../suggest.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../theme.dart';
import '../bag_photos.dart';
import '../widgets/bag_photo.dart';
import '../widgets/best_recipe.dart';
import '../widgets/buy_again.dart';
import '../widgets/next_brew_card.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';
import 'add_rating_screen.dart';

// Everything about one bag: origin, freshness, best recipe and history.
class BeanScreen extends StatefulWidget {
  const BeanScreen({super.key, required this.beanId});

  final int beanId;

  @override
  State<BeanScreen> createState() => _BeanScreenState();
}

class _BeanScreenState extends State<BeanScreen> {
  Bean? _bean;
  List<Bean> _beans = [];
  List<Brew> _brews = [];
  List<TasteRating> _ratings = [];
  Map<int, bool> _grinderDirection = {}; // brewId -> its grinder's own "higher = finer", where set

  // Which way "finer" goes for this brew: its grinder's setting, else the app-wide one.
  bool _higherIsFiner(Brew b) => _grinderDirection[b.id] ?? AppSettings.instance.higherIsFiner;
  bool _showAll = false;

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
    final bean = beans.where((b) => b.id == widget.beanId).firstOrNull;
    if (bean == null) {
      Navigator.pop(context); // deleted from the edit screen
      return;
    }
    setState(() {
      _bean = bean;
      _beans = beans;
      _brews = brews;
      _ratings = ratings;
      _grinderDirection = grinderDirection;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  // Undo is only offered right away, for a mis-tap. A finished bag never goes back on the shelf
  // with its old brews; buying it again starts a new bag instead.
  Future<void> _markFinished() async {
    final b = _bean!;
    await DatabaseHelper.instance.updateBean(b.withFinished(true));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Moved to Finished. History kept.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await DatabaseHelper.instance.updateBean(b);
          if (mounted) _load();
        },
      ),
    ));
    _load();
  }

  Future<void> _buyAgain() async {
    final id = await buyAgain(context, _bean!, _beans);
    if (id == null || !mounted) return;
    // Show the new bag in place of the finished one; the old one stays on the Finished shelf.
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BeanScreen(beanId: id)));
  }

  // For a bag marked finished by mistake, any time later. It comes back as the same bag, brews and all.
  Future<void> _putBack() async {
    final b = _bean!;
    final count = _brews.where((x) => x.beanId == b.id).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Put this bag back on the shelf?'),
        content: Text('Only if you marked it finished by mistake. It comes back with its '
            '$count ${count == 1 ? 'brew' : 'brews'} and counts in Insights again.\n\n'
            'Bought a new bag? Use "Bought it again" instead, so it starts fresh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Put it back')),
        ],
      ),
    );
    if (ok != true) return;
    await DatabaseHelper.instance.updateBean(b.withFinished(false));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Back on the shelf')));
    _load();
  }

  // For a coffee added again with "Add bean" instead of "Bought it again": link it to its earlier bag
  // so the best recipe carries over. Bags that come after this one are left out, so no loop is made.
  Future<void> _linkEarlier() async {
    final b = _bean!;
    final c = context.pantry;
    final options = _beans.where((x) => x.id != b.id && !earlierBagIds(x, _beans).contains(b.id)).toList()
      ..sort((x, y) {
        final sameX = x.brand.toLowerCase() == b.brand.toLowerCase() ? 0 : 1;
        final sameY = y.brand.toLowerCase() == b.brand.toLowerCase() ? 0 : 1;
        return sameX != sameY ? sameX - sameY : y.roastDate.compareTo(x.roastDate);
      });
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Which earlier bag was the same coffee?', style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final x in options)
              ListTile(
                title: Text(x.title),
                subtitle: Text([
                  if (x.name != null) x.brand,
                  x.country,
                  'roasted ${_date(x.roastDate)}',
                  if (x.isFinished == 1) 'finished',
                ].join(' · ')),
                trailing: Icon(Icons.link, color: c.accent),
                onTap: () => Navigator.pop(ctx, x.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await DatabaseHelper.instance.updateBean(b.withPrevious(picked));
    _load();
  }

  Future<void> _unlink() async {
    await DatabaseHelper.instance.updateBean(_bean!.withPrevious(null));
    _load();
  }

  // "Follows your bag roasted 15 Nov · Unlink", or a button to link one.
  Widget _linkRow(PantryColors c, Bean b) {
    final prev = _beans.where((x) => x.id == b.previousBeanId).firstOrNull;
    if (prev == null) {
      if (_beans.length < 2) return const SizedBox.shrink();
      return Center(
        child: TextButton.icon(
          onPressed: _linkEarlier,
          icon: const Icon(Icons.link, size: 18),
          label: const Text('Same coffee as an earlier bag?'),
        ),
      );
    }
    return Row(
      children: [
        Icon(Icons.link, color: c.muted, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text('Follows your bag roasted ${_date(prev.roastDate)}',
              style: TextStyle(color: c.muted, fontSize: 12.5)),
        ),
        TextButton(onPressed: _unlink, child: const Text('Unlink')),
      ],
    );
  }

  String _date(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    return d == null ? '?' : DateFormat('d MMM yyyy').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final b = _bean;
    if (b == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final c = context.pantry;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final finished = b.isFinished == 1;
    final split = bagStats(b.id, _brews, _ratings);
    final stats = split.main;
    // Suggestions use this bag and the earlier bags of the same coffee, one per method used.
    final chain = [b.id!, ...earlierBagIds(b, _beans)];
    final next = finished ? <Suggestion>[] : [for (final m in methodsOf(chain, _brews)) ?suggestNext(chain, m, _brews, _ratings, higherIsFiner: _higherIsFiner)];
    final days = daysSinceRoast(b.roastDate, DateTime.now());

    final mine = _brews.where((x) => x.beanId == b.id).toList()
      ..sort((x, y) => (y.date ?? DateTime(2000)).compareTo(x.date ?? DateTime(2000)));
    // A finished bag is an archive, so its whole history is shown.
    final shown = _showAll || finished ? mine : mine.take(5).toList();

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.only(bottom: bottom + 96),
            children: [
              _hero(c, b),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.title, style: Theme.of(context).textTheme.headlineLarge),
                    if ((b.name ?? '').trim().isNotEmpty) Text(b.brand.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 12, letterSpacing: 0.8)),
                    if (finished)
                      _finishedBanner(c, b)
                    else if (days != null && days >= 0)
                      _freshness(c, b, days),
                    const SizedBox(height: 12),
                    _facts(c, b),
                    if (b.isBlend == 1 && (b.notes ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Blend: ${b.notes}', style: TextStyle(color: c.muted, fontSize: 13)),
                    ],
                    const SizedBox(height: 14),
                    Row(children: [
                      _stat(c, stats.avgScore?.toStringAsFixed(0) ?? '–', split.avgLabel),
                      const SizedBox(width: 24),
                      _stat(c, '${split.total}', split.total == 1 ? 'brew' : 'brews'),
                      const SizedBox(width: 24),
                      _stat(c, stats.bestScore?.toString() ?? '–', 'best score'),
                    ]),
                    if (split.split != null) ...[
                      const SizedBox(height: 4),
                      Text(split.split!, style: TextStyle(color: c.muted, fontSize: 12.5)),
                    ],
                    // Ratings drive the suggestions, so an unrated last brew is one tap away.
                    if (!finished && mine.isNotEmpty && !_ratings.any((r) => r.brewId == mine.first.id)) ...[
                      const SizedBox(height: 12),
                      _rateBanner(c, mine.first),
                    ],
                    if (next.isNotEmpty) const SizedBox(height: 12),
                    for (final s in next) NextBrewCard(suggestion: s, onBrew: () => _open(brewFromSuggestion(s, b.id!))),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
                      child: BestRecipe(stats: stats, title: finished ? 'BEST FROM THIS BAG' : 'BEST RECIPE'),
                    ),
                    if (mine.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text('History', style: Theme.of(context).textTheme.titleLarge),
                      for (final x in shown) _historyRow(c, x),
                      if (mine.length > 5 && !finished)
                        TextButton(
                          onPressed: () => setState(() => _showAll = !_showAll),
                          child: Text(_showAll ? 'Show fewer' : 'Show all ${mine.length}'),
                        ),
                    ],
                    const SizedBox(height: 12),
                    if (!finished) ...[
                      _linkRow(c, b),
                      Center(
                        child: TextButton(
                          onPressed: _markFinished,
                          child: Text('Mark bag as finished', style: TextStyle(color: c.muted)),
                        ),
                      ),
                    ] else
                      Center(
                        child: TextButton(
                          onPressed: _putBack,
                          child: Text('Finished by mistake? Put it back', style: TextStyle(color: c.muted)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Positioned(top: top + 8, left: 12, child: _roundButton(c, Icons.arrow_back, 'Back', () => Navigator.pop(context))),
          Positioned(
            top: top + 8,
            right: 12,
            child: _roundButton(c, Icons.edit_outlined, 'Edit bean', () => _open(AddBeanScreen(existingBean: b))),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: bottom + 16,
            child: finished
                ? ElevatedButton.icon(
                    onPressed: _buyAgain,
                    icon: const Icon(Icons.replay),
                    label: const Text('Bought it again'),
                  )
                : ElevatedButton(
                    onPressed: () => _open(AddBrewScreen(beanId: b.id)),
                    child: const Text('Brew with this bean'),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _hero(PantryColors c, Bean b) {
    return SizedBox(
      height: 270,
      child: Stack(
        fit: StackFit.expand,
        children: [
          BagImage(b.photo, cacheWidth: 900, grey: b.isFinished == 1),
          // Darker at the top for the buttons, fading into the page at the bottom.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0x55000000), const Color(0x00000000), const Color(0x00000000), c.bg],
                stops: const [0, 0.3, 0.7, 1],
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 34,
            child: _roundButton(c, b.photo == null ? Icons.add_a_photo_outlined : Icons.photo_camera_outlined,
                b.photo == null ? 'Add a photo of the bag' : 'Change photo', _changePhoto),
          ),
        ],
      ),
    );
  }

  Future<void> _changePhoto() async {
    final b = _bean!;
    final choice = await askForPhoto(context, current: b.photo);
    if (choice == null) return;
    final next = switch (choice) { NewPhoto(:final name) => name, RemovePhoto() => null };
    await DatabaseHelper.instance.updateBean(b.withPhoto(next));
    await BagPhotos.deleteIfUnused(b.photo, await DatabaseHelper.instance.getBeans());
    if (mounted) _load();
  }

  // Replaces the freshness bar on a finished bag: when it was roasted and when it ran out.
  Widget _finishedBanner(PantryColors c, Bean b) {
    final dates = 'Roasted ${_date(b.roastDate)}${b.finishedAt == null ? '' : ' · finished ${_date(b.finishedAt)}'}';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.inventory_2_outlined, color: c.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Finished bag', style: TextStyle(fontWeight: FontWeight.w700)),
                Text(dates, style: TextStyle(color: c.muted, fontSize: 12)),
                Text('Kept as history. Not counted in Insights.', style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _freshness(PantryColors c, Bean b, int days) {
    const scaleDays = 42; // bar covers six weeks
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Roasted '),
                  TextSpan(text: days == 1 ? '1 day ago' : '$days days ago', style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' · ${DateFormat('d MMM').format(DateTime.parse(b.roastDate))}'),
                ]), style: const TextStyle(fontSize: 13)),
              ),
              _chip(c, roastStage(days)),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, box) {
            final x = (days / scaleDays).clamp(0.0, 1.0) * box.maxWidth;
            return SizedBox(
              height: 16,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 8,
                        // stretch: an empty ColoredBox has no height of its own
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(flex: 7, child: ColoredBox(color: c.soft)),
                          Expanded(flex: 14, child: ColoredBox(color: c.accent)),
                          Expanded(flex: 14, child: ColoredBox(color: Color.lerp(c.accent, c.soft, 0.55)!)),
                          Expanded(flex: 7, child: ColoredBox(color: c.line)),
                        ]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (x - 2).clamp(0.0, box.maxWidth - 4),
                    top: 0,
                    child: Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(color: c.bg, width: 1),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(flex: 7, child: _zoneLabel(c, 'Resting')),
            Expanded(flex: 14, child: _zoneLabel(c, 'Peak')),
            Expanded(flex: 14, child: _zoneLabel(c, 'Good')),
            Expanded(flex: 7, child: _zoneLabel(c, 'Past', end: true)),
          ]),
        ],
      ),
    );
  }

  Widget _zoneLabel(PantryColors c, String t, {bool end = false}) =>
      Text(t, textAlign: end ? TextAlign.end : TextAlign.start, style: TextStyle(color: c.muted, fontSize: 10.5));

  Widget _facts(PantryColors c, Bean b) {
    bool has(String? v) => v != null && v.trim().isNotEmpty;
    final facts = <(String, String)>[
      ('Country', b.country),
      if (has(b.region)) ('Region', b.region!),
      if (has(b.process)) ('Process', b.process!),
      if (has(b.altitude)) ('Altitude', b.altitude!),
      if (has(b.roastLevel) && b.roastLevel != 'Unknown') ('Roast', b.roastLevel),
      ('Type', b.isBlend == 1 ? 'Blend' : 'Single origin'),
    ];
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 16) / 3;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in facts)
            Container(
              width: w,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.$1, style: TextStyle(color: c.muted, fontSize: 10.5)),
                  Text(f.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
            ),
        ],
      );
    });
  }

  Widget _rateBanner(PantryColors c, Brew last) {
    final when = last.date == null ? '' : ' · ${DateFormat('d MMM, HH:mm').format(last.date!)}';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.star_border, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Rate your last brew', style: TextStyle(fontWeight: FontWeight.w700)),
                Text('${brewTitle(last)}$when · it shapes your next one', style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
            onPressed: () => _open(AddRatingScreen(brew: last)),
            child: const Text('Rate it'),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(PantryColors c, Brew x) {
    final score = _ratings.where((r) => r.brewId == x.id).firstOrNull?.overallScore;
    final day = x.date == null ? '–' : DateFormat('d MMM').format(x.date!);
    return InkWell(
      onTap: () => _open(AddBrewScreen(existingBrew: x)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(
          children: [
            SizedBox(width: 60, child: Text(day, style: TextStyle(color: c.muted, fontSize: 12))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(brewTitle(x), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  Text([brewSpec(x), if (x.grindSetting.isNotEmpty) 'grind ${x.grindSetting}'].join(' · '),
                      style: TextStyle(color: c.muted, fontSize: 12)),
                  if ((x.notes ?? '').isNotEmpty)
                    Text(x.notes!, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.muted, fontSize: 12, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            if (score != null) Text('$score', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 17)),
          ],
        ),
      ),
    );
  }

  Widget _roundButton(PantryColors c, IconData icon, String tooltip, VoidCallback onTap) {
    return Material(
      color: c.card,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(icon: Icon(icon, color: c.ink, size: 20), tooltip: tooltip, onPressed: onTap),
    );
  }

  Widget _chip(PantryColors c, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(color: c.accent, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _stat(PantryColors c, String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: TextStyle(color: c.accent, fontSize: 21, fontWeight: FontWeight.w700)),
        Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
      ],
    );
  }
}
