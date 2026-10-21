import 'package:flutter/material.dart';
import 'add_bean_screen.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';

class HomeScreen extends StatefulWidget { // StatefulWidget means the screen can update
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState(); //creates an active memory container to hold data
}

class _HomeScreenState extends State<HomeScreen> {
  List<Bean> myBeans = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    refreshBeans();
  }

Future<void> refreshBeans() async {
  setState(() => isLoading = true);
  myBeans = await DatabaseHelper.instance.getBeans();
  setState(() => isLoading = false);
}

  @override
  Widget build(BuildContext context) {
    return Scaffold (
      appBar: AppBar(
        title: const Text('CoffeeLog'),
      ),

      body: isLoading
        ? const Center(child: CircularProgressIndicator())
        : myBeans.isEmpty
          ? const Center(child: Text('No beans saved yet. Tap + to add one!'))
          : ListView.builder(
            itemCount: myBeans.length,
            itemBuilder: (context, index) {
              final bean = myBeans[index];
              return Card(
                margin:const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const Icon(Icons.coffee_maker),
                  title: Text(bean.brand),
                  subtitle: Text(bean.name ?? 'Unknown blend'),
                ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AddBeanScreen ()),
          );
          refreshBeans();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
