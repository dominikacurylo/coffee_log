import 'package:flutter/material.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import 'add_rating_screen.dart';

class HomeScreen extends StatefulWidget { // StatefulWidget means the screen can update
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState(); //creates an active memory container to hold data
}

class _HomeScreenState extends State<HomeScreen> {
  List<Bean> myBeans = [];
  List<Brew> myBrews = [];
  bool _showingBeans = true;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    refreshBeans();
  }

Future<void> refreshBeans() async {
  setState(() => isLoading = true);
  myBeans = await DatabaseHelper.instance.getBeans();
  myBrews = await DatabaseHelper.instance.getBrews();
  myBrews.sort((a, b) => (b.date ?? DateTime.now()).compareTo(a.date ?? DateTime.now()));
  setState(() => isLoading = false);
}
@override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Header
          const SliverAppBar(
            floating: true, // Makes the header reappear as soon as we scroll up
            title: Text(
              'Good Morning', 
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              Padding(
                padding: EdgeInsets.only(right: 16.0),
                child: Icon(Icons.account_circle, size: 32), // Place for profile/settings
              ),
            ],
          ),

          //The Toggle Buttons (Beans vs Brews)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        // Changes color based on whether it is selected
                        backgroundColor: _showingBeans ? Colors.brown : Colors.grey[200],
                        foregroundColor: _showingBeans ? Colors.white : Colors.black87,
                        elevation: 0,
                      ),
                      onPressed: () {
                        setState(() {
                          _showingBeans = true;
                        });
                      },
                      child: const Text('My Beans'),
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: !_showingBeans ? Colors.brown : Colors.grey[200],
                        foregroundColor: !_showingBeans ? Colors.white : Colors.black87,
                        elevation: 0,
                      ),
                      onPressed: () {
                        setState(() {
                          _showingBeans = false;
                        });
                      },
                      child: const Text('Recent Brews'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          //Content Area (Grid or List)
          _showingBeans 
              ? _buildBeansGrid() 
              : _buildBrewsList(),
        ],
      ),

floatingActionButton: FloatingActionButton(
        onPressed: () async {
          if (_showingBeans) {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddBeanScreen()),
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddBrewScreen()),
            );
          }
          refreshBeans(); 
        },
        child: const Icon(Icons.add),
      ),
    );
  }
Widget _buildBeansGrid() {
  if(myBeans.isEmpty) {
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.all(32.0),
      child: Center(
        child: Text('No beans saved yet. Tap + to add one!'),
      ),
    ),
    );
  }
  return SliverPadding(
    padding: const EdgeInsets.all(16.0),
    sliver: SliverGrid(
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: 16.0,
      crossAxisSpacing: 16.0,
      childAspectRatio: 0.75,
      ),
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) {
          final bean = myBeans[index];

          return GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddBeanScreen(existingBean: bean),
                ),
              );
              refreshBeans();
            },
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 7,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF5F5F5),
                        borderRadius: BorderRadius.vertical(top:Radius.circular(16)),
                    ),
                    child: const Center(child: Icon(Icons.camera_alt, size: 32, color: Colors.grey),
                    ),
                    ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              bean.brand,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bean.country,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
        childCount: myBeans.length,
      ),
  ),
  );
}

  // Function to build the Brew List
  // Function to build the Brew List
  Widget _buildBrewsList() {
    if (myBrews.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: Center(
            child: Text('No brews logged yet. Tap + to add one!'),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) {
          final brew = myBrews[index];
          final matchingBean = myBeans.where((b) => b.id == brew.beanId).firstOrNull;
          final beanName = matchingBean != null ? matchingBean.brand : 'Unknown Bean';

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.brown.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.coffee, color: Colors.brown),
              ),
              title: Text(
                '${brew.method} • $beanName',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            subtitle: Builder(
            builder: (context) {
              String gramsText = '${brew.coffeeGrams}g in';
              if (brew.waterGrams != null) {
                gramsText += ' • ${brew.waterGrams}g out';
              } else if (brew.yieldGrams != null) {
                gramsText += ' • ${brew.yieldGrams}g out';
              }

              //Format the date
              String timeString = brew.date?.toString().substring(0, 16) ?? '';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(gramsText),
                  const SizedBox(height: 4),
                  Text(timeString, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              );
            }
          ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.star_border, color: Colors.orange),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AddRatingScreen(brew: brew),
                        ),
                      );
                      // In the future, we will refresh here to show a filled star if rated!
                    },
                  ),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
              onTap: () async {
                // Tapping a past brew opens it in Edit Mode
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddBrewScreen(existingBrew: brew),
                  ),
                );
                refreshBeans();
              },
            ),
          );
        },
        childCount: myBrews.length,
      ),
    );
  }
}
