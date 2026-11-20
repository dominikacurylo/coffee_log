import 'package:flutter/material.dart';
import '../models/equipment.dart';
import '../database/database_helper.dart';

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
    final brandController = TextEditingController(text: existing?.brand ?? '');
    final nameController = TextEditingController(text: existing?.name ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');
    String type = existing?.type ?? equipmentTypes.first;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add equipment' : 'Edit equipment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: equipmentTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setDialogState(() => type = v!),
                ),
                TextField(controller: brandController, decoration: const InputDecoration(labelText: 'Brand (Required)')),
                TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Name (Required)')),
                TextField(controller: notesController, decoration: const InputDecoration(labelText: 'Notes (Optional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(
              onPressed: () {
                if (brandController.text.trim().isEmpty || nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Please enter a Brand and Name')),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final notes = notesController.text.trim();
      final item = Equipment(
        id: existing?.id,
        type: type,
        brand: brandController.text.trim(),
        name: nameController.text.trim(),
        notes: notes.isEmpty ? null : notes,
      );
      if (existing == null) {
        await DatabaseHelper.instance.insertEquipment(item);
      } else {
        await DatabaseHelper.instance.updateEquipment(item);
      }
      await _load();
    }
    brandController.dispose();
    nameController.dispose();
    notesController.dispose();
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
      backgroundColor: const Color(0xFFF9F9F9),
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
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        title: Text('${item.brand} ${item.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(item.notes == null ? item.type : '${item.type} • ${item.notes}'),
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
