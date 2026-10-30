import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingBean == null? 'Add New Bean' : 'Edit Bean'),
      ), 
      // We change Column to ListView so the screen can scroll if the keyboard covers the fields!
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
            // We explicitly tell the user this is optional
            decoration: const InputDecoration(labelText: 'Bean Name (Optional)'), 
          ),
          const SizedBox(height: 16),

          // New field for Country
          TextField(
            controller: _countryController,
            decoration: const InputDecoration(labelText: 'Country (Required)'),
          ),
          const SizedBox(height: 16),

          // New field for Roast Level
          TextField(
            controller: _roastLevelController,
            decoration: const InputDecoration(labelText: 'Roast Level (e.g., Light, Medium)'),
          ),
          const SizedBox(height: 16),

          // A beautiful toggle switch for the Blend status
          SwitchListTile(
            title: const Text('Blend'),
            value: _isBlend,
            onChanged: (bool newValue) {
              setState(() {
                _isBlend = newValue; // Updates the switch when tapped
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
              final brandText = _brandController.text;
              final nameText = _nameController.text;
              final countryText = _countryController.text;
              final roastLevelText = _roastLevelController.text;

              // We now check if Brand OR Country are empty, since both are required by your database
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
                roastDate: widget.existingBean?.roastDate ?? DateTime.now().toIso8601String(),
                isBlend: _isBlend ? 1 : 0,
                notes: _isBlend ? _blendDetailsController.text : null, // Converts the true/false switch into SQLite's 1 or 0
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