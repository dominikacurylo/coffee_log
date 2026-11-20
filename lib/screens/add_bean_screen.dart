import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/bean.dart';
import '../database/database_helper.dart';

class AddBeanScreen extends StatefulWidget {
  final Bean? existingBean; //variable to hold a bean if we edit it
  const AddBeanScreen({super.key, this.existingBean});

  @override
  State<AddBeanScreen> createState() => _AddBeanScreenState();
}

class _AddBeanScreenState extends State<AddBeanScreen> {
  final TextEditingController _brandController = TextEditingController(); //grab text from user
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _countryController = TextEditingController();
  final TextEditingController _roastLevelController = TextEditingController();
  final TextEditingController _blendDetailsController = TextEditingController();
  bool _isBlend = false;
  late DateTime _roastDate;

  @override
  void initState() {
    super.initState();
    _roastDate = DateTime.tryParse(widget.existingBean?.roastDate ?? '') ?? DateUtils.dateOnly(DateTime.now());
    if(widget.existingBean != null) {
      final bean = widget.existingBean!;
      _brandController.text = bean.brand;
      _nameController.text = bean.name ?? '';
      _countryController.text =bean.country;
      _roastLevelController.text = bean.roastLevel;
      _isBlend = bean.isBlend == 1;

      if(_isBlend) {
        _blendDetailsController.text = bean.notes ??'';
      }
    }
  }
  @override
  void dispose() {
    _brandController.dispose();
    _nameController.dispose();
    _countryController.dispose();
    _roastLevelController.dispose();
    _blendDetailsController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete bean?'),
        content: const Text('Brews made with this bean are kept, but will show as "Unknown Bean".'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingBean == null? 'Add New Bean' : 'Edit Bean'),
        actions: [
          if (widget.existingBean != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete bean',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          TextField(
            controller: _brandController,
            decoration: const InputDecoration(labelText: 'Brand (Required)'),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Bean Name (Optional)'), 
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _countryController,
            decoration: const InputDecoration(labelText: 'Country (Required)'),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _roastLevelController,
            decoration: const InputDecoration(labelText: 'Roast Level (e.g., Light, Medium)'),
          ),
          const SizedBox(height: 8),

          // Printed on the bag; the bean page uses it to show how fresh the coffee is.
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Roast date'),
            subtitle: Text(DateFormat('d MMM yyyy').format(_roastDate)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _roastDate.isAfter(now) ? now : _roastDate,
                firstDate: DateTime(now.year - 2),
                lastDate: now,
              );
              if (picked != null) setState(() => _roastDate = picked);
            },
          ),
          const SizedBox(height: 8),

          SwitchListTile(
            title: const Text('Blend'),
            value: _isBlend,
            onChanged: (bool newValue) {
              setState(() {
                _isBlend = newValue;
              });
            },
          ),
          if(_isBlend) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _blendDetailsController,
              decoration: const InputDecoration(
                labelText: 'Blend Proportions (e.g. 50% Brazil, 50% Columbia)',
              ),
            ),
          ],          
          const SizedBox(height: 32),

          ElevatedButton(
            onPressed: () async {
              final brandText = _brandController.text.trim();
              final nameText = _nameController.text.trim();
              final countryText = _countryController.text.trim();
              final roastLevelText = _roastLevelController.text.trim();

              if (brandText.isEmpty || countryText.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a Brand and Country')),
                );
                return;
              }

              final newBean = Bean(
                id: widget.existingBean?.id,
                brand: brandText,
                // If they left the name blank, we save it as a blank string or null
                name: nameText.isEmpty ? null : nameText, 
                country: countryText,
                roastLevel: roastLevelText.isEmpty ? 'Unknown' : roastLevelText,
                // region/altitude/process have no input field yet; keep them when editing
                region: widget.existingBean?.region,
                altitude: widget.existingBean?.altitude,
                process: widget.existingBean?.process,
                roastDate: _roastDate.toIso8601String(),
                isBlend: _isBlend ? 1 : 0,
                notes: _isBlend ? _blendDetailsController.text : null, // Converts the true/false switch into SQLite's 1 or 0
                isFinished: widget.existingBean?.isFinished ?? 0,
              );

              if (widget.existingBean == null) {
              await DatabaseHelper.instance.insertBean(newBean);
              } else {
                await DatabaseHelper.instance.updateBean(newBean);
              }

              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: Text(widget.existingBean == null ? 'Save Bean' : 'Update Bean'),
          ),
        ],
      ),
      );
  }
}