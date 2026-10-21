import 'package:flutter/material.dart';

class AddBeanScreen extends StatefulWidget {
  const AddBeanScreen({super.key});

  @override
  State<AddBeanScreen> createState() => _AddBeanScreenState();
}

class _AddBeanScreenState extends State<AddBeanScreen> {
  final TextEditingController _brandController = TextEditingController(); //grab text from user
  final TextEditingController _nameController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
      title: const Text('Add New Bean'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0), // padding gives some room at the edes of added form
      child: Column(
        children: [
          //text input function
          TextField(
            controller: _brandController,
            decoration: const InputDecoration(labelText: 'Brand (e. g., Lavazza)'),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Bean Name (e. g., Espresso Italiano)'),
            ),
            const SizedBox(height: 32),

            //The save button
            ElevatedButton(
              onPressed: () {
                print("Brand: ${_brandController.text}");
                print("Name: ${_nameController.text}");
              },
              child: const Text('Save Bean'),
              ),
        ],
        ),
        ),
      );
  }
}