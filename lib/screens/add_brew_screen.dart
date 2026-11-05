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
    _loadBreans();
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
          TextField(
            controller: _grindController,
            decoration: const InputDecoration(labelText: 'Grinder Setting (Required)'), 
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _coffeeGramsController,
            decoration: const InputDecoration(labelText: 'Grams of Coffee'),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _waterGramsController,
            decoration: const InputDecoration(labelText: 'Amount of water'),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _tempController,
            decoration: const InputDecoration(labelText: 'Water temperature' ),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _timeController,
            decoration: const InputDecoration(labelText: 'Brew time [s]' ),
          ),
          const SizedBox(height: 16),
        ]
      ),
    );
}
}