import 'package:flutter/material.dart';
import '../models/brew.dart';
import '../models/bean.dart';
import '../models/equipment.dart';
import '../database/database_helper.dart';

class AddBrewScreen extends StatefulWidget {
  final Brew? existingBrew;
  final bool isRepeat;
  final int? beanId; // pre-selects a bean for a new brew
  const AddBrewScreen({super.key, this.existingBrew, this.isRepeat = false, this.beanId});
  
  @override
  State<AddBrewScreen> createState() => _AddBrewScreenState();
}

class _AddBrewScreenState extends State<AddBrewScreen> {
  final TextEditingController _grindController = TextEditingController();
  final TextEditingController _coffeeGramsController = TextEditingController();
  final TextEditingController _waterGramsController = TextEditingController();
  final TextEditingController _tempController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _yieldController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;

  String _selectedMethod = 'Filter' ;
  int? _selectedBeanId;
  List<Bean> _availableBeans = [];
  List<Equipment> _availableEquipment = [];
  final Set<int> _selectedEquipmentIds = {};

  @override
  void initState() {
    super.initState();
    _loadBeans();
    _selectedBeanId = widget.beanId;
    if(widget.existingBrew != null) {
      final brew = widget.existingBrew!;
      _selectedMethod = brew.method;
      _selectedBeanId = brew.beanId;
      _grindController.text = brew.grindSetting;
      _coffeeGramsController.text = brew.coffeeGrams?.toString() ?? '';
      _waterGramsController.text = brew.waterGrams?.toString() ?? '';
      _tempController.text = brew.waterTemp?.toString() ?? '';
  if (brew.method == 'Cold Brew' && brew.brewTimeSeconds != null) {
    _timeController.text = (brew.brewTimeSeconds! / 3600).round().toString();
  } else {
    _timeController.text = brew.brewTimeSeconds?.toString() ?? '';
  }
      _selectedDate = widget.isRepeat ? DateTime.now() : (brew.date ?? DateTime.now());
      _yieldController.text = brew.yieldGrams?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _grindController.dispose();
    _coffeeGramsController.dispose();
    _waterGramsController.dispose();
    _tempController.dispose();
    _timeController.dispose();
    _yieldController.dispose();
    super.dispose();
  }

  // Accepts "18,5" as well as "18.5" (many phone keyboards type a comma)
  double? _parseNumber(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete brew?'),
        content: const Text('This brew and its rating will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteBrew(widget.existingBrew!.id!);
    if (mounted) Navigator.pop(context);
  }

Future<void> _loadBeans() async {
  final beans = await DatabaseHelper.instance.getBeans();
  final equipment = await DatabaseHelper.instance.getEquipment();
  final brewId = widget.existingBrew?.id;
  final linkedIds = brewId == null ? <int>[] : await DatabaseHelper.instance.getEquipmentIdsForBrew(brewId);
  if (!mounted) return;
  setState(() {
    _availableBeans = beans;
    _availableEquipment = equipment;
    _selectedEquipmentIds.addAll(linkedIds);
    // If the selected bean was deleted, reset to null
    if (_selectedBeanId != null && !_availableBeans.any((b) => b.id == _selectedBeanId)) {
      _selectedBeanId = null;
    }
    _isLoading = false;
  });
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingBrew == null || widget.isRepeat ? 'Add New Brew' : 'Edit Brew'),
        actions: [
          // Only when editing an existing brew (not for new or repeated ones)
          if (widget.existingBrew != null && !widget.isRepeat)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete brew',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: _isLoading 
      ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedMethod,
            decoration: const InputDecoration(labelText: 'Brewing Method'),
            items: ['Filter', 'Espresso', 'Cold Brew'].map((String method) {
              return DropdownMenuItem(value: method, child: Text(method));
            }).toList(),
            onChanged: (String? newValue) {
              setState(() {
                _selectedMethod = newValue!; // Triggers the UI to redraw and hide/show fields
              });
            },
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Brew Date & Time'),
            // Substring(0,16) cleanly formats the date without needing extra packages
            subtitle: Text(_selectedDate.toString().substring(0, 16)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              // Opens the calendar
              final now = DateTime.now();
              final DateTime? pickedDate = await showDatePicker(
                context: context,
                initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
                firstDate: DateTime(2000),
                lastDate: now,
              );
              if (pickedDate != null && context.mounted) {
                // Opens the clock
                final TimeOfDay? pickedTime = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(_selectedDate),
                );
                if (pickedTime != null && mounted) {
                  setState(() {
                    _selectedDate = DateTime(
                      pickedDate.year, pickedDate.month, pickedDate.day,
                      pickedTime.hour, pickedTime.minute,
                    );
                  });
                }
              }
            },
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<int?>(
            initialValue: _selectedBeanId,
            decoration: const InputDecoration(labelText: 'Coffee Bean (Optional)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('None (Add later)')),
              //Loop through database beans to build menu
              ..._availableBeans.map((Bean bean) {
                return DropdownMenuItem<int?>(value: bean.id, child: Text('${bean.brand} - ${bean.country}'),
                );
              }),
            ],
            onChanged: (int? newValue) {
              setState(() {
                _selectedBeanId = newValue;
              });
            },
          ),
          const SizedBox(height: 16),

          if (_availableEquipment.isNotEmpty) ...[
            const Text('Equipment (Optional)'),
            Wrap(
              spacing: 8,
              children: _availableEquipment.map((e) {
                return FilterChip(
                  label: Text('${e.brand} ${e.name}'),
                  selected: _selectedEquipmentIds.contains(e.id),
                  onSelected: (selected) => setState(() {
                    selected ? _selectedEquipmentIds.add(e.id!) : _selectedEquipmentIds.remove(e.id);
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],

          TextField(
            controller: _grindController,
            decoration: const InputDecoration(labelText: 'Grind Setting (Required)'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _coffeeGramsController,
            decoration: const InputDecoration(labelText: 'Grams of Coffee'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),

          const SizedBox(height: 16),
          if(_selectedMethod == 'Filter' || _selectedMethod == 'Cold Brew') ...[
            TextField(
              controller: _waterGramsController,
              decoration: const InputDecoration(labelText: 'Amount of water(g)'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
          ],
          if(_selectedMethod == 'Filter') ...[
            TextField(
              controller: _tempController,
              decoration: const InputDecoration(labelText: 'Water temperature (°C)'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _timeController,
            decoration:  InputDecoration(labelText: _selectedMethod == 'Cold Brew' ? 'Time of brewing [hours]' : 'Brew time [s]',),
            keyboardType: TextInputType.number,
          ),
                    if (_selectedMethod == 'Espresso') ...[
          TextField(
          controller: _yieldController,
          decoration: const InputDecoration(labelText: 'Amount brewed (g)'),
          keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          ],
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () async {
              final grindText = _grindController.text.trim();

              if (grindText.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a Grind Setting')),
                );
                return;
              }
              int? parsedTime = int.tryParse(_timeController.text);
              if (parsedTime != null && _selectedMethod == 'Cold Brew') {
                parsedTime = parsedTime * 3600; // Converts hours to seconds
              }
              final newBrew = Brew(
                id: widget.isRepeat ? null : widget.existingBrew?.id, //same ID after editing
                method: _selectedMethod,
                beanId: _selectedBeanId,
                date: _selectedDate,
                grindSetting: grindText,
                coffeeGrams: _parseNumber(_coffeeGramsController.text),
                waterGrams: _parseNumber(_waterGramsController.text),
                waterTemp:  _parseNumber(_tempController.text),
                brewTimeSeconds: parsedTime,
                yieldGrams: _parseNumber(_yieldController.text),
                // These have no input field yet; keep them so editing does not erase them
                waterType: widget.existingBrew?.waterType,
                notes: widget.existingBrew?.notes,
              );
              final int brewId;
              if(widget.existingBrew == null || widget.isRepeat) {
                brewId = await DatabaseHelper.instance.insertBrew(newBrew);
              } else {
                await DatabaseHelper.instance.updateBrew(newBrew);
                brewId = newBrew.id!;
              }
              await DatabaseHelper.instance.setBrewEquipment(brewId, _selectedEquipmentIds);
              if(context.mounted) {
                Navigator.pop(context);
              }
            },
            child: Text((widget.existingBrew == null || widget.isRepeat) ? 'Save Brew' : 'Update Brew'),
          ),
        ],
      ),
    );
  }
}