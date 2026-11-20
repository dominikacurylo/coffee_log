import 'package:flutter/material.dart';
import '../brew_stats.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../theme.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';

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
  bool _loading = true;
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
    if (!mounted) return;
    setState(() {
      _beans = beans;
      _brews = brews;
      _ratings = ratings;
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(greeting, style: TextStyle(color: c.muted, fontSize: 13)),
                Text('Pantry', style: Theme.of(context).textTheme.headlineLarge),
              ],
            ),
          ),
          if (_beans.isEmpty) ..._empty(c) else ..._shelfView(c),
        ],
      ),
    );
  }

  // ---------- shelf ----------

  List<Widget> _shelfView(PantryColors c) {
    final index = _selected.clamp(0, _beans.length - 1);
    return [
      SizedBox(
        height: 184,
        child: PageView.builder(
          controller: _shelf,
          itemCount: _beans.length,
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
              onTap: () => _shelf.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: _bag(_beans[i]),
            ),
          ),
        ),
      ),
      _plank(c),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _detail(c, _beans[index])),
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
              Image.asset('assets/images/bean_placeholder.jpg', fit: BoxFit.cover, cacheWidth: 300),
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
                  b.name ?? b.brand,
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
    final s = beanStats(b.id, _brews, _ratings);
    final facts = [if (b.name != null) b.brand, b.country, if (b.process != null && b.process!.isNotEmpty) b.process!];
    final hasRoast = b.roastLevel.isNotEmpty && b.roastLevel != 'Unknown';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text(b.name ?? b.brand, style: Theme.of(context).textTheme.headlineSmall)),
            if (hasRoast) _chip(c, '${b.roastLevel} roast'),
          ],
        ),
        const SizedBox(height: 2),
        Text(facts.join(' · '), style: TextStyle(color: c.muted, fontSize: 12.5)),
        const SizedBox(height: 10),
        Row(
          children: [
            _stat(c, s.avgScore?.toStringAsFixed(1) ?? '–', 'avg rating'),
            const SizedBox(width: 24),
            _stat(c, '${s.brewCount}', s.brewCount == 1 ? 'brew' : 'brews'),
          ],
        ),
        const SizedBox(height: 12),
        _recipeCard(c, b, s),
      ],
    );
  }

  Widget _recipeCard(PantryColors c, Bean b, BeanStats s) {
    final best = s.best;
    final Widget body;
    if (best != null) {
      final extras = [
        if (best.grindSetting.isNotEmpty) 'grind ${best.grindSetting}',
        if (best.waterTemp != null) '${best.waterTemp!.round()} °C',
      ];
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BEST RECIPE · ${s.bestScore}/10',
              style: TextStyle(color: c.accent, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
          const SizedBox(height: 2),
          Text('${best.method} · ${brewSpec(best)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (extras.isNotEmpty) Text(extras.join(' · '), style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      );
    } else {
      body = Text(
        s.brewCount == 0
            ? 'No brews with this bean yet.'
            : '${s.brewCount} ${s.brewCount == 1 ? 'brew' : 'brews'}, none rated yet. Rate one to see your best recipe here.',
        style: TextStyle(color: c.muted, fontSize: 13),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => widget.onOpen(AddBeanScreen(existingBean: b)),
                child: const Text('Edit bean'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
                onPressed: () => widget.onOpen(best != null ? AddBrewScreen(existingBrew: best, isRepeat: true) : const AddBrewScreen()),
                child: Text(best != null ? 'Brew again' : 'Log a brew'),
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

  List<Widget> _empty(PantryColors c) {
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
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ghost(62, 84, Icons.local_mall_outlined, 0.6),
          ghost(80, 106, Icons.add, 0),
          ghost(62, 84, Icons.local_mall_outlined, -0.6),
        ],
      ),
      const SizedBox(height: 10),
      _plank(c),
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
