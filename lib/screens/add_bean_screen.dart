import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../models/bean.dart';
import '../database/database_helper.dart';
import '../theme.dart';
import '../widgets/add_text_dialog.dart';

// Roast names as printed on bags. Older beans may hold free text (e.g. "Light"); it is kept until changed.
const roastOptions = ['Espresso', 'Filter', 'Omni'];
const processOptions = ['Washed', 'Natural', 'Honey', 'Anaerobic'];

class AddBeanScreen extends StatefulWidget {
  final Bean? existingBean; //variable to hold a bean if we edit it
  const AddBeanScreen({super.key, this.existingBean});

  @override
  State<AddBeanScreen> createState() => _AddBeanScreenState();
}

class _AddBeanScreenState extends State<AddBeanScreen> {
  final _brand = TextEditingController();
  final _name = TextEditingController();
  final _country = TextEditingController();
  final _region = TextEditingController();
  final _altitude = TextEditingController();
  final _blend = TextEditingController();
  String? _roast;
  String? _process;
  bool _isBlend = false;
  late DateTime _roastDate;
  bool _saving = false; // a second tap on Save must not add the bag twice
  // Processes the user typed in on any bean; built-in ones are always shown and never drop off.
  List<String> _customProcesses = [];

  bool get _editing => widget.existingBean != null;

  @override
  void initState() {
    super.initState();
    final b = widget.existingBean;
    _roastDate = DateTime.tryParse(b?.roastDate ?? '') ?? DateUtils.dateOnly(DateTime.now());
    if (b != null) {
      _brand.text = b.brand;
      _name.text = b.name ?? '';
      _country.text = b.country;
      _region.text = b.region ?? '';
      _altitude.text = b.altitude ?? '';
      _roast = b.roastLevel == 'Unknown' ? null : b.roastLevel;
      _process = b.process;
      _isBlend = b.isBlend == 1;
      if (_isBlend) _blend.text = b.notes ?? '';
    }
    _loadCustomProcesses();
  }

  Future<void> _loadCustomProcesses() async {
    final beans = await DatabaseHelper.instance.getBeans();
    if (mounted) setState(() => _customProcesses = customChoices(beans.map((b) => b.process), processOptions));
  }

  Future<void> _addProcess() async {
    final name = await showAddTextDialog(context, title: 'Add a process', hint: 'e.g. Carbonic maceration');
    if (name == null || !mounted) return;
    // Reuse an existing one that only differs in capitals ("washed" -> "Washed").
    final existing = [...processOptions, ..._customProcesses].where((p) => p.toLowerCase() == name.toLowerCase()).firstOrNull;
    setState(() {
      if (existing == null) _customProcesses.insert(0, name);
      _process = existing ?? name;
    });
  }

  @override
  void dispose() {
    for (final c in [_brand, _name, _country, _region, _altitude, _blend]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this bag?'),
        content: const Text('For a bag added by mistake. It is removed for good, not moved to Finished. '
            'Brews made with it are kept, but will show as "No bean".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteBean(widget.existingBean!.id!);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickRoastDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _roastDate.isAfter(now) ? now : _roastDate,
      firstDate: DateTime(2000), // the picker throws if the current date is before firstDate
      lastDate: now,
    );
    if (picked != null) setState(() => _roastDate = picked);
  }

  Future<void> _save() async {
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    if (_brand.text.trim().isEmpty || _country.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter the roaster and the country')));
      return;
    }
    if (_saving) return;
    _saving = true;
    final bean = Bean(
      id: widget.existingBean?.id,
      brand: _brand.text.trim(),
      name: opt(_name),
      country: _country.text.trim(),
      region: opt(_region),
      altitude: opt(_altitude),
      process: _process,
      roastLevel: _roast ?? 'Unknown',
      roastDate: _roastDate.toIso8601String(),
      isBlend: _isBlend ? 1 : 0,
      notes: _isBlend ? opt(_blend) : null,
      isFinished: widget.existingBean?.isFinished ?? 0,
      finishedAt: widget.existingBean?.finishedAt,
      previousBeanId: widget.existingBean?.previousBeanId,
    );
    if (_editing) {
      await DatabaseHelper.instance.updateBean(bean);
    } else {
      await DatabaseHelper.instance.insertBean(bean);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    // Keep an old free-text value selectable so editing never silently drops it.
    final roasts = [...roastOptions, if (_roast != null && !roastOptions.contains(_roast)) _roast!];
    final processes = [
      ...processOptions,
      ..._customProcesses,
      if (_process != null && !processOptions.contains(_process) && !_customProcesses.contains(_process)) _process!,
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Close without saving', onPressed: () => Navigator.pop(context)),
        title: Text(_editing ? 'Edit bean' : 'New bean'),
        actions: [
          if (_editing) IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete bag', onPressed: _confirmDelete),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _field('Roaster', _brand, hint: 'e.g. Onyx Coffee Lab', required: true),
          _field('Coffee name', _name, hint: 'e.g. Guji Hambela'),
          Row(
            children: [
              Expanded(child: _field('Country', _country, hint: 'Ethiopia', required: true)),
              const SizedBox(width: 10),
              Expanded(child: _field('Region', _region, hint: 'Guji')),
            ],
          ),
          _field('Altitude', _altitude, hint: 'e.g. 2000 m'),
          _label(c, 'Process'),
          _choices(c, processes, _process, (v) => setState(() => _process = v), onAdd: _addProcess, addLabel: 'Add process'),
          _label(c, 'Roast'),
          _choices(c, roasts, _roast, (v) => setState(() => _roast = v)),
          const SizedBox(height: 14),
          _tile(
            c,
            child: ListTile(
              title: const Text('Roast date'),
              subtitle: Text(DateFormat('d MMM yyyy').format(_roastDate)),
              trailing: Icon(Icons.calendar_today, color: c.accent),
              onTap: _pickRoastDate,
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            c,
            child: SwitchListTile(
              title: const Text('This is a blend'),
              value: _isBlend,
              onChanged: (v) => setState(() => _isBlend = v),
            ),
          ),
          if (_isBlend) ...[
            const SizedBox(height: 10),
            _field('Blend proportions', _blend, hint: 'e.g. 50% Brazil, 50% Colombia'),
          ],
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _save, child: Text(_editing ? 'Save changes' : 'Put it on the shelf')),
        ],
      ),
    );
  }

  Widget _label(PantryColors c, String text) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(text.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );

  Widget _field(String label, TextEditingController controller, {String? hint, bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: required ? '$label *' : label, hintText: hint),
      ),
    );
  }

  // Single choice; tapping the selected chip clears it (both fields are optional).
  Widget _choices(PantryColors c, List<String> options, String? selected, ValueChanged<String?> onChanged,
      {VoidCallback? onAdd, String addLabel = 'Add'}) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o),
            selected: o == selected,
            showCheckmark: false,
            onSelected: (on) => onChanged(on ? o : null),
            selectedColor: c.accent,
            backgroundColor: c.card,
            side: BorderSide(color: o == selected ? c.accent : c.line),
            labelStyle: TextStyle(color: o == selected ? c.onAccent : c.ink, fontWeight: FontWeight.w700),
          ),
        if (onAdd != null)
          ActionChip(avatar: Icon(Icons.add, size: 18, color: c.accent), label: Text(addLabel), onPressed: onAdd),
      ],
    );
  }

  Widget _tile(PantryColors c, {required Widget child}) => Material(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}
