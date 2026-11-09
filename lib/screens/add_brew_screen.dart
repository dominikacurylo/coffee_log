import 'package:flutter/material.dart';
import '../models/brew.dart';
import '../models/bean.dart';
import '../database/database_helper.dart';

class AddBrewScreen extends StatefulWidget {
  final Brew? existingBrew;
  const AddBrewScreen({super.key, this.existingBrew});
  
  @override
  State<AddBrewScreen> createState() => _AddBrewScreenState();
}

class _AddBrewScreenState extends State<AddBrewScreen> {
  final TextEditingController _methodController = TextEditingController();
  final TextEditingController _grindController = TextEditingController();
  final TextEditingController _coffeeGramsController = TextEditingController();
  final TextEditingController _waterGramsController = TextEditingController();
  final TextEditingController _tempController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();

  String _selectedMethod = 'Filter' ;
  int? _selectedBeanId;
  List<Bean> _availableBeans = [];

  @override
  void initState() {
    super.initState();
    _loadBeans();
    if(widget.existingBrew != null) {
      final brew = widget.existingBrew!;
      _methodController.text = brew.method;
      _grindController.text = brew.grindSetting;
      _coffeeGramsController.text = brew.coffeeGrams?.toString() ?? '';
      _waterGramsController.text = brew.waterGrams?.toString() ?? '';
      _tempController.text = brew.waterTemp?.toString() ?? '';
      _timeController.text = brew.brewTimeSeconds?.toString() ?? '';
    }
  }

  Future<void> _loadBeans() async {
    final beans = await DatabaseHelper.instance.getBeans();
    setState(() {
      _availableBeans = beans;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingBrew == null? 'Add New Brew' : 'Edit Brew'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          DropdownButtonFormField<String>(
            value: _selectedMethod,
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

          DropdownButtonFormField<int?>(
            value: _selectedBeanId,
            decoration: const InputDecoration(labelText: 'Coffee Bean (Optional)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('None (Add later)')),
              //Loop through database beans to build menu
              ..._availableBeans.map((Bean bean) {
                return DropdownMenuItem<int?>(value: bean.id, child: Text(bean.country)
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

          TextField(
            controller: _grindController,
            decoration: const InputDecoration(labelText: 'Grind Setting (Required)'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _coffeeGramsController,
            decoration: const InputDecoration(labelText: 'Grams of Coffee'),
          ),
          const SizedBox(height: 16),
          if(_selectedMethod == 'Filter' || _selectedMethod == 'ColdBrew') ...[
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
            decoration:  const InputDecoration(labelText: 'Brew time [s]'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () async {
              final grindText = _grindController.text;

              if (grindText.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a Grind Setting')),
                );
                return;
              }
              final newBrew = Brew(
                id: widget.existingBrew?.id, //same ID after editing
                method: _selectedMethod,
                beanId: _selectedBeanId,
                date: widget.existingBrew?.date ?? DateTime.now(),
                grindSetting: grindText,
                coffeeGrams: double.tryParse(_coffeeGramsController.text),
                waterGrams: double.tryParse(_waterGramsController.text),
                waterTemp:  double.tryParse(_tempController.text),
                brewTimeSeconds: int.tryParse(_timeController.text),
              );
              if(widget.existingBrew == null) {
                await DatabaseHelper.instance.insertBrew(newBrew);
              } else {
                //await DatabaseHelper.instance.updateBrew(newBrew);
              }
              if(context.mounted) {
                Navigator.pop(context);
              }
            },
            child: Text(widget.existingBrew == null? 'Save Brew' : 'Update Brew'),
          ),
        ],
      ),
    );
  }
}