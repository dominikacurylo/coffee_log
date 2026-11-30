import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/brew.dart';
import '../settings.dart';
import '../theme.dart';
import 'add_brew_screen.dart';

// Tools tab: a brew timer and a ratio calculator, and a button that logs a brew with both.
class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key, required this.onOpen});

  final Future<void> Function(Widget screen) onOpen;

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  // Kept outside the widget, so the timer keeps running and the numbers stay while you look at
  // another tab (the tab's widget is rebuilt each time you come back).
  static final _watch = Stopwatch();
  static String? _method;
  static double? _ratio; // null = the usual ratio from Settings
  static String _coffeeText = '', _outText = '';
  static bool _outTyped = false; // which amount the user typed last; the other one follows
  static int _steepHours = 12; // cold brew steeps for hours, so it gets a number instead of a stopwatch

  late final _coffee = TextEditingController(text: _coffeeText);
  late final _out = TextEditingController(text: _outText);
  Timer? _tick;

  String get method => _method ?? AppSettings.instance.defaultMethod;
  double get ratio => _ratio ?? AppSettings.instance.ratio(method);
  bool get _espresso => method == 'Espresso';
  bool get _cold => method == 'Cold Brew';

  @override
  void initState() {
    super.initState();
    if (_watch.isRunning) _startTicking();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _coffee.dispose();
    _out.dispose();
    super.dispose();
  }

  // ---------- timer ----------

  // Redraws the clock while it runs. A running timer stays running when hidden (cold brew), just not redrawn.
  void _startTicking() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!_cold) setState(() {});
    });
  }

  void _startStop() => setState(() {
        if (_watch.isRunning) {
          _watch.stop();
          _tick?.cancel();
        } else {
          _watch.start();
          _startTicking();
        }
      });

  void _reset() => setState(() {
        _watch
          ..stop()
          ..reset();
        _tick?.cancel();
      });

  static String _clock(Duration d) {
    final m = d.inMinutes % 60, s = d.inSeconds % 60;
    final mm = d.inHours > 0 ? '${d.inHours}:${m.toString().padLeft(2, '0')}' : '$m';
    return '$mm:${s.toString().padLeft(2, '0')}';
  }

  // ---------- ratio ----------

  static double? _parse(String t) {
    final v = double.tryParse(t.trim().replaceAll(',', '.'));
    return v != null && v.isFinite && v > 0 && v < 100000 ? v : null;
  }

  static String _fmt(double v) {
    final r = (v * 10).round() / 10;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  // Fills in the amount the user did not type last.
  void _follow() {
    final coffee = _parse(_coffee.text), out = _parse(_out.text);
    if (_outTyped) {
      _coffee.text = out == null ? '' : _fmt(out / ratio);
    } else {
      _out.text = coffee == null ? '' : _fmt(coffee * ratio);
    }
    _coffeeText = _coffee.text;
    _outText = _out.text;
  }

  void _setRatio(double v) => setState(() {
        _ratio = v;
        _follow();
      });

  void _setMethod(String m) => setState(() {
        _method = m;
        _ratio = null; // back to that method's usual ratio
        _follow();
      });

  // ---------- log ----------

  void _log() {
    _watch.stop();
    _tick?.cancel();
    final seconds = _cold ? _steepHours * 3600 : _watch.elapsed.inSeconds;
    final coffee = _parse(_coffee.text), out = _parse(_out.text);
    widget.onOpen(AddBrewScreen(
      // Grind and bean are still to fill in; everything measured here is carried over.
      existingBrew: Brew(
        method: method,
        grindSetting: '',
        coffeeGrams: coffee,
        waterGrams: _espresso ? null : out,
        yieldGrams: _espresso ? out : null,
        brewTimeSeconds: seconds > 0 ? seconds : null,
      ),
      isRepeat: true,
      tip: 'Filled in from Tools. Pick the bean and add the grind setting.',
    ));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    final (min, max) = ratioLimits[method]!;
    final step = _espresso ? 0.25 : 0.5;
    final outLabel = _espresso ? 'Drink weight' : 'Water';

    // Top to bottom in the order you brew: pick the method, weigh, brew, log.
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text('Tools', style: Theme.of(context).textTheme.headlineLarge),
          _step(c, 1, 'Method'),
          Wrap(
            spacing: 8,
            children: [
              for (final m in brewMethods)
                ChoiceChip(
                  label: Text(m),
                  selected: m == method,
                  showCheckmark: false,
                  onSelected: (_) => _setMethod(m),
                  selectedColor: c.accent,
                  labelStyle: TextStyle(color: m == method ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
                ),
            ],
          ),
          _step(c, 2, 'Recipe', hint: 'Type either amount and the other follows.'),
          _card(
            c,
            Column(children: [
              Row(children: [
                const Expanded(child: Text('Ratio', style: TextStyle(fontWeight: FontWeight.w700))),
                Text('1 : ${_fmt(ratio)}', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 18)),
                IconButton(
                  tooltip: 'Lower ratio (stronger)',
                  icon: const Icon(Icons.remove),
                  onPressed: ratio - step >= min - 0.001 ? () => _setRatio(ratio - step) : null,
                ),
                IconButton(
                  tooltip: 'Higher ratio (weaker)',
                  icon: const Icon(Icons.add),
                  onPressed: ratio + step <= max + 0.001 ? () => _setRatio(ratio + step) : null,
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _amount(_coffee, 'Coffee', typedOut: false)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.swap_horiz, color: c.muted)),
                Expanded(child: _amount(_out, outLabel, typedOut: true)),
              ]),
            ]),
          ),
          if (_cold) ...[
            _step(c, 3, 'Steep', hint: 'Cold brew sits for hours, so set how long instead of timing it.'),
            _card(
              c,
              Row(children: [
                const Expanded(child: Text('Steep time', style: TextStyle(fontWeight: FontWeight.w700))),
                Text('$_steepHours h', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 18)),
                IconButton(
                  tooltip: 'One hour less',
                  icon: const Icon(Icons.remove),
                  onPressed: _steepHours > 1 ? () => setState(() => _steepHours--) : null,
                ),
                IconButton(
                  tooltip: 'One hour more',
                  icon: const Icon(Icons.add),
                  onPressed: _steepHours < 48 ? () => setState(() => _steepHours++) : null,
                ),
              ]),
            ),
          ] else ...[
            _step(c, 3, 'Brew', hint: 'Keeps running while you look at other tabs.'),
            _card(
              c,
              Column(children: [
                Text(
                  _clock(_watch.elapsed),
                  style: TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()], // digits don't jump as they change
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(onPressed: _watch.elapsed == Duration.zero ? null : _reset, child: const Text('Reset')),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
                      onPressed: _startStop,
                      icon: Icon(_watch.isRunning ? Icons.pause : Icons.play_arrow),
                      label: Text(_watch.isRunning ? 'Pause' : (_watch.elapsed == Duration.zero ? 'Start' : 'Resume')),
                    ),
                  ],
                ),
              ]),
            ),
          ],
          _step(c, 4, 'Log it', hint: 'Opens the brew form with all of the above. You add the bean and grind.'),
          ElevatedButton.icon(
            onPressed: _log,
            icon: const Icon(Icons.local_cafe_outlined),
            label: const Text('Log this brew'),
          ),
        ],
      ),
    );
  }

  // "2  RECIPE" with a numbered circle, and an optional one-line hint under it.
  Widget _step(PantryColors c, int n, String title, {String? hint}) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Row(children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: c.soft,
            child: Text('$n', style: TextStyle(color: c.accent, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Text(title.toUpperCase(), style: TextStyle(color: c.ink, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Expanded(child: Text(hint, style: TextStyle(color: c.muted, fontSize: 11.5))),
          ],
        ]),
      );

  Widget _amount(TextEditingController ctrl, String label, {required bool typedOut}) => TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(labelText: label, suffixText: 'g'),
        onChanged: (_) => setState(() {
          _outTyped = typedOut;
          _follow();
        }),
      );

  Widget _card(PantryColors c, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
        child: child,
      );
}
