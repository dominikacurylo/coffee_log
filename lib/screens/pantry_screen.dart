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
import '../widgets/bag_photo.dart';
import '../widgets/best_recipe.dart';
import '../widgets/buy_again.dart';
import '../widgets/next_brew_card.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';
import 'add_rating_screen.dart';
import 'bean_screen.dart';
import 'settings_screen.dart';

// Home tab: the bean shelf, or a first-step screen when no beans are saved.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key, required this.onOpen});

  // Opens a screen and reloads the app's tabs when it closes.
  final Future<void> Function(Widget screen) onOpen;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  final _shelf = PageController(viewportFraction: 0.4);
  List<Bean> _beans = [];
  List<Brew> _brews = [];
  List<TasteRating> _ratings = [];
  Map<int, bool> _grinderDirection = {}; // brewId -> its grinder's own "higher = finer", where set

  // Which way "finer" goes for this brew: its grinder's setting, else the app-wide one.
  bool _higherIsFiner(Brew b) => _grinderDirection[b.id] ?? AppSettings.instance.higherIsFiner;
  bool _loading = true;
  bool _finished = false; // which shelf is shown: on the shelf, or finished bags
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _shelf.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = context.pantry;
    final hour = DateTime.now().hour;
    final greeting = _beans.isEmpty
        ? 'Welcome to CoffeeLog'
        : (hour < 12 ? 'Good morning' : (hour < 18 ? 'Good afternoon' : 'Good evening'));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 40), // bottom: room for the + button
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(greeting, style: TextStyle(color: c.muted, fontSize: 13)),
                      Text('Pantry', style: Theme.of(context).textTheme.headlineLarge),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  icon: Icon(Icons.settings_outlined, color: c.muted),
                  onPressed: () => widget.onOpen(const SettingsScreen()),
                ),
                // Quick add, without going through the circle menu.
                IconButton.filledTonal(
                  tooltip: 'Add a bean',
                  icon: const Icon(Icons.add),
                  onPressed: () => widget.onOpen(const AddBeanScreen()),
                ),
              ],
            ),
          ),
          if (_beans.isEmpty) ..._empty(c) else ...[_segment(c), ..._shelfView(c)],
        ],
      ),
    );
  }

  // ---------- shelf ----------

  Widget _segment(PantryColors c) {
    final onShelf = _beans.where((b) => b.isFinished == 0).length;
    Widget tab(String label, bool finished) {
      final on = _finished == finished;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () {
              if (_shelf.hasClients) _shelf.jumpToPage(0); // start the other shelf at its first bag
              setState(() {
                _finished = finished;
                _selected = 0;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on ? c.card : Colors.transparent,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: on ? c.ink : c.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        tab('On the shelf · $onShelf', false),
        tab('Finished · ${_beans.length - onShelf}', true),
      ]),
    );
  }

  List<Widget> _shelfView(PantryColors c) {
    final shown = _beans.where((b) => (b.isFinished == 1) == _finished).toList();
    if (shown.isEmpty) {
      // Same drawn empty shelf as the first-launch screen, with words for this shelf.
      return [
        ..._ghostShelf(c, _finished ? Icons.inventory_2_outlined : Icons.add),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Text(_finished ? 'No finished bags yet' : 'Your shelf is empty', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                _finished
                    ? 'When a bag runs out, open it and tap "Mark bag as finished". It moves here with its history, and stops counting in Insights.'
                    : 'Every bag is finished. Add the next coffee you are brewing with.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13.5),
              ),
              if (!_finished) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(onPressed: () => widget.onOpen(const AddBeanScreen()), child: const Text('Add a bean')),
                ),
              ],
            ],
          ),
        ),
      ];
    }
    final index = _selected.clamp(0, shown.length - 1);
    return [
      SizedBox(
        height: 184,
        child: PageView.builder(
          controller: _shelf,
          itemCount: shown.length,
          onPageChanged: (i) => setState(() => _selected = i),
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: _shelf,
            builder: (context, child) {
              final page = _shelf.hasClients && _shelf.position.haveDimensions ? _shelf.page! : _selected.toDouble();
              final d = (i - page).clamp(-1.5, 1.5);
              final scale = 1 - d.abs() * 0.17;
              // The centre bag faces you, the others turn away like on a shelf.
              return Opacity(
                opacity: (1 - d.abs() * 0.3).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(-d * 0.7)
                    ..multiply(Matrix4.diagonal3Values(scale, scale, 1)),
                  child: child,
                ),
              );
            },
            child: GestureDetector(
              // Tap the bag in the middle to open it; tap a side bag to bring it to the middle.
              onTap: () => i == index
                  ? widget.onOpen(BeanScreen(beanId: shown[i].id!))
                  : _shelf.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: _bag(shown[i]),
            ),
          ),
        ),
      ),
      _plank(c),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _detail(c, shown[index])),
    ];
  }

  Widget _bag(Bean b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 16, offset: Offset(0, 10))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              BagImage(b.photo, cacheWidth: 300, grey: b.isFinished == 1),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xB3000000)],
                    stops: [0.5, 1],
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Text(
                  b.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _plank(PantryColors c) {
    return Container(
      height: 12,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.plankTop, c.plankBottom]),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 6))],
      ),
    );
  }

  Widget _detail(PantryColors c, Bean b) {
    final split = bagStats(b.id, _brews, _ratings);
    final s = split.main;
    final named = (b.name ?? '').trim().isNotEmpty; // otherwise roaster and country are the title already
    final facts = [if (named) b.brand, if (named) b.country, if (b.process != null && b.process!.isNotEmpty) b.process!];
    final finishedOn = DateTime.tryParse(b.finishedAt ?? '');
    final hasRoast = b.roastLevel.isNotEmpty && b.roastLevel != 'Unknown';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text(b.title, style: Theme.of(context).textTheme.headlineSmall)),
            if (hasRoast) _chip(c, '${b.roastLevel} roast'),
          ],
        ),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(facts.join(' · '), style: TextStyle(color: c.muted, fontSize: 12.5)),
        ],
        if (b.isFinished == 1) ...[
          const SizedBox(height: 6),
          _chip(c, finishedOn == null ? 'Finished bag' : 'Finished ${DateFormat('d MMM').format(finishedOn)}'),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            _stat(c, s.avgScore?.toStringAsFixed(0) ?? '–', split.avgLabel),
            const SizedBox(width: 24),
            _stat(c, '${split.total}', split.total == 1 ? 'brew' : 'brews'),
          ],
        ),
        if (split.split != null) Text(split.split!, style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 12),
        _recipeCard(c, b, s),
      ],
    );
  }

  Widget _recipeCard(PantryColors c, Bean b, BeanStats s) {
    final best = s.best;
    final finished = b.isFinished == 1;
    // A new bag with no rated brews yet shows the best recipe of its earlier bags instead.
    final earlier = best == null && !finished ? earlierBagsStats(b, _beans, _brews, _ratings) : null;
    final useEarlier = earlier?.best != null;
    // The main button brews the suggestion for the method used last with this coffee.
    final chain = [b.id!, ...earlierBagIds(b, _beans)];
    final methods = finished ? <String>[] : methodsOf(chain, _brews);
    final next = methods.isEmpty ? null : suggestNext(chain, methods.first, _brews, _ratings, higherIsFiner: _higherIsFiner);
    final last = (_brews.where((x) => x.beanId == b.id).toList()
          ..sort((x, y) => (y.date ?? DateTime(2000)).compareTo(x.date ?? DateTime(2000))))
        .firstOrNull;
    final unrated = !finished && last != null && !_ratings.any((r) => r.brewId == last.id);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (useEarlier) ...[
            BestRecipe(stats: s),
            const SizedBox(height: 8),
            BestRecipe(stats: earlier!, title: 'BEST FROM EARLIER BAGS'),
          ] else
            BestRecipe(stats: s, title: finished ? 'BEST FROM THIS BAG' : 'BEST RECIPE'),
          if (next != null) ...[
            const SizedBox(height: 6),
            Text('Next ${next.recipe.method.toLowerCase()}: ${next.headline.toLowerCase()} · ${recipeLine(next.recipe)}',
                style: TextStyle(color: c.accent, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
          if (unrated)
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              onPressed: () => widget.onOpen(AddRatingScreen(brew: last)),
              icon: const Icon(Icons.star_border, size: 18),
              label: const Text('Rate your last brew'),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => widget.onOpen(BeanScreen(beanId: b.id!)),
                child: Text(finished ? 'See history' : 'Open bean'),
              ),
              if (finished)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
                  onPressed: () async {
                    final id = await buyAgain(context, b, _beans);
                    if (id != null) widget.onOpen(BeanScreen(beanId: id));
                  },
                  child: const Text('Bought it again'),
                )
              else
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
                  onPressed: () => widget.onOpen(next != null ? brewFromSuggestion(next, b.id!) : AddBrewScreen(beanId: b.id)),
                  child: Text(next != null ? 'Next brew' : 'Log a brew'),
                ),
            ],
          ),
        ],
      ),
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

  // ---------- empty shelf ----------

  // Outlines of three bags on the plank: "nothing here yet".
  List<Widget> _ghostShelf(PantryColors c, IconData centre) {
    Widget ghost(double w, double h, IconData icon, double turn) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY(turn),
          child: Container(
            width: w,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              border: Border.all(color: c.ghost, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: c.ghost, size: 28),
          ),
        );
    return [
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ghost(62, 84, Icons.local_mall_outlined, 0.6),
          ghost(80, 106, centre, 0),
          ghost(62, 84, Icons.local_mall_outlined, -0.6),
        ],
      ),
      const SizedBox(height: 10),
      _plank(c),
    ];
  }

  List<Widget> _empty(PantryColors c) {
    Widget step(String n, String label) => Expanded(
          child: Column(
            children: [
              CircleAvatar(radius: 15, backgroundColor: c.soft, child: Text(n, style: TextStyle(color: c.accent, fontSize: 12))),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
            ],
          ),
        );

    return [
      ..._ghostShelf(c, Icons.add),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            Text('Your shelf is empty', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Add the coffee you are brewing with. Every brew you log is filed under its bean, '
              'so your best recipe is always one tap away.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => widget.onOpen(const AddBeanScreen()),
                child: const Text('Add your first bean'),
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpen(const AddBrewScreen()),
              child: const Text('or log a brew without a bean'),
            ),
            const SizedBox(height: 8),
            Divider(color: c.line),
            const SizedBox(height: 8),
            Row(children: [step('1', 'Add a bean'), step('2', 'Log a brew'), step('3', 'Rate it')]),
          ],
        ),
      ),
    ];
  }
}
