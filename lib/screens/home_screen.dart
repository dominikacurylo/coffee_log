import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget { // StatefulWidget means the screen can update
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState(); //creates an active memory container to hold data
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CoffeeLog'),
      ),

      body: const Center(
        child: Text('Welcome to CoffeeLog!'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          print("Add button tapped!");
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
