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
  setState(() => isLoading = true); //redraws the screen to show a loading spinner
  myBeans = await DatabaseHelper.instance.getBeans(); // get every item on myBeans list
  setState(() => isLoading = false); //redraws the screen from loading spinner to showing the list
}

  @override
  Widget build(BuildContext context) {
    return Scaffold (
      appBar: AppBar(
        title: const Text('CoffeeLog'),
      ),

      body: isLoading 
        ? const Center(child: CircularProgressIndicator())//if isLoading is true - show the spinner
        : myBeans.isEmpty //if
          ? const Center(child: Text('No beans saved yet. Tap + to add one!'))
          : ListView.builder( //else
            itemCount: myBeans.length,
            itemBuilder: (context, index) {
              final bean = myBeans[index];
              return Card(
                margin:const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile( //row with an icon, title and subtitle
                  leading: const Icon(Icons.coffee_maker),
                  title: Text(bean.brand),
                  subtitle: Text(bean.country),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (context) => AddBeanScreen(existingBean: bean),
                    ),
                    );
                    refreshBeans();
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (BuildContext context) {
                          return AlertDialog(
                            title: const Text('Delete Bean?'),
                            content: Text('Are you sure you want to delete ${bean.brand}?'),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                },
                                child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await DatabaseHelper.instance.deleteBean(bean.id!);
                                    if (context.mounted) {
                                      Navigator.pop(context);
                                    }
                                    refreshBeans();
                                  },
                                  child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push( //Open the Add Bean screen, and then pause and wait until the user comes back.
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
