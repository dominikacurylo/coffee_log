import 'package:flutter/material.dart';
import '../models/equipment.dart';
import '../database/database_helper.dart';
import '../settings.dart';

const equipmentTypes = ['Grinder', 'Brewer', 'Kettle', 'Scale', 'Other'];

class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key});

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen> {
  List<Equipment> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await DatabaseHelper.instance.getEquipment();
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoading = false;
    });
  }

  // One dialog for both add (existing == null) and edit.
  Future<void> _showForm({Equipment? existing}) async {
    final item = await showDialog<Equipment>(context: context, builder: (_) => _EquipmentDialog(existing: existing));
    if (item == null) return; // cancelled
    if (existing == null) {
      await DatabaseHelper.instance.insertEquipment(item);
    } else {
      await DatabaseHelper.instance.updateEquipment(item);
    }
    await _load();
  }

  Future<void> _confirmDelete(Equipment item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete equipment?'),
        content: Text('"${item.brand} ${item.name}" will be removed from your brews too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteEquipment(item.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Equipment')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No equipment yet. Tap + to add some!'))
              : ListView.builder(
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Theme.of(context).colorScheme.outline),
                      ),
                      child: ListTile(
                        title: Text('${item.brand} ${item.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text([
                          item.type,
                          if (item.higherIsFiner != null) item.higherIsFiner == 1 ? 'higher = finer' : 'lower = finer',
                          ?item.notes,
                        ].join(' • ')),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete equipment',
                          onPressed: () => _confirmDelete(item),
                        ),
                        onTap: () => _showForm(existing: item),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// Add/edit dialog. It owns its text controllers, so they are freed only after the dialog has
// fully closed (freeing them right after showDialog returned caused a red error screen).
class _EquipmentDialog extends StatefulWidget {
  const _EquipmentDialog({this.existing});

  final Equipment? existing;

  @override
  State<_EquipmentDialog> createState() => _EquipmentDialogState();
}

class _EquipmentDialogState extends State<_EquipmentDialog> {
  late final _brand = TextEditingController(text: widget.existing?.brand ?? '');
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late String _type = widget.existing?.type ?? equipmentTypes.first;
  // A grinder's direction; starts from the app-wide setting for a new grinder (or one never set).
  late bool _higherIsFiner = widget.existing?.higherIsFiner == null
      ? AppSettings.instance.higherIsFiner
      : widget.existing!.higherIsFiner == 1;
  bool _tried = false; // show "required" errors only after the first Save tap

  @override
  void dispose() {
    _brand.dispose();
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final brand = _brand.text.trim(), name = _name.text.trim(), notes = _notes.text.trim();
    if (brand.isEmpty || name.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    Navigator.pop(
      context,
      Equipment(
        id: widget.existing?.id,
        type: _type,
        brand: brand,
        name: name,
        notes: notes.isEmpty ? null : notes,
        higherIsFiner: _type == 'Grinder' ? (_higherIsFiner ? 1 : 0) : null, // only grinders count clicks
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String? required(TextEditingController c) => _tried && c.text.trim().isEmpty ? 'Required' : null;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add equipment' : 'Edit equipment'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              // An older type that is no longer in the list stays selectable (the dropdown throws otherwise).
              items: {...equipmentTypes, _type}.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setState(() => _type = v!),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _brand,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: 'Brand *', errorText: required(_brand)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: 'Name *', errorText: required(_name)),
            ),
            const SizedBox(height: 10),
            TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes')),
            if (_type == 'Grinder')
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Higher number = finer'),
                subtitle: Text(_higherIsFiner ? 'Finer: 7.4 → 7.6' : 'Off: lower number = finer (7.4 → 7.2)'),
                value: _higherIsFiner,
                onChanged: (v) => setState(() => _higherIsFiner = v),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
