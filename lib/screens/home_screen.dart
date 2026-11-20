import 'package:flutter/material.dart';
import 'add_bean_screen.dart';
import 'add_brew_screen.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import 'add_rating_screen.dart';
import 'equipment_screen.dart';

class HomeScreen extends StatefulWidget { // StatefulWidget means the screen can update
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState(); //creates an active memory container to hold data
}

class _HomeScreenState extends State<HomeScreen> {
  List<Bean> myBeans = [];
  List<Brew> myBrews = [];
  List<TasteRating> myRatings = [];
  Map<int, List<String>> _equipmentByBrew = {};
  bool _showingBeans = true;
  bool isLoading = true;

  //Search and Filter State
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedMethodFilter = 'All'; // 'All', 'Filter', 'Espresso', 'Cold Brew'
  String _selectedBeanFilter = 'All';   // 'All', 'Single Origin', 'Blend'

  //Getters for Filtered Data
  List<Bean> get filteredBeans {
    return myBeans.where((bean) {
      final matchesSearch = _searchQuery.isEmpty ||
          bean.brand.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          bean.country.toLowerCase().contains(_searchQuery.toLowerCase());

      bool matchesFilter = true;
      if (_selectedBeanFilter == 'Single Origin') {
        matchesFilter = bean.isBlend == 0;
      } else if (_selectedBeanFilter == 'Blend') {
        matchesFilter = bean.isBlend == 1;
      }

      return matchesSearch && matchesFilter;
    }).toList();
  }

  List<Brew> get filteredBrews {
    return myBrews.where((brew) {
      // Find bean name for searching
      final matchingBean = myBeans.where((b) => b.id == brew.beanId).firstOrNull;
      final beanName = matchingBean?.brand ?? '';

      // 1. Text Search match (method or bean brand)
      final matchesSearch = _searchQuery.isEmpty ||
          brew.method.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          beanName.toLowerCase().contains(_searchQuery.toLowerCase());

      // 2. Method filter match
      final matchesFilter = _selectedMethodFilter == 'All' ||
          brew.method.toLowerCase() == _selectedMethodFilter.toLowerCase();

      return matchesSearch && matchesFilter;
    }).toList();
  }

    @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    refreshBeans();
  }

  Future<void> refreshBeans() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    final beans = await DatabaseHelper.instance.getBeans();
    final brews = await DatabaseHelper.instance.getBrews();
    final ratings = await DatabaseHelper.instance.getTasteRatings();
    final equipmentByBrew = await DatabaseHelper.instance.getEquipmentNamesByBrew();
    brews.sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
    if (!mounted) return;
    setState(() {
      myBeans = beans;
      myBrews = brews;
      myRatings = ratings;
      _equipmentByBrew = equipmentByBrew;
      isLoading = false;
    });
  }
@override
  Widget build(BuildContext context) {
    return Scaffold(
      // 1. Add a soft off-white background so the white cards actually stand out
      backgroundColor: const Color(0xFFF9F9F9), 
      
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120.0,
            floating: false,
            pinned: true, // Keeps "Good Morning" visible when you scroll down
            backgroundColor: Colors.brown[800],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 16.0, bottom: 16.0),
              title: const Text(
                'Good Morning', 
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF5D4037), Color(0xFF3E2723)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.coffee_maker_outlined, color: Colors.white),
                tooltip: 'My equipment',
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const EquipmentScreen()),
                  );
                  if (mounted) refreshBeans();
                },
              ),
              const Padding(
                padding: EdgeInsets.only(right: 16.0),
                child: Icon(Icons.account_circle, size: 32, color: Colors.white),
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
          _buildSearchAndFilterBar(),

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
          if (mounted) {
            refreshBeans();
          } 
        },
        child: const Icon(Icons.add),
      ),
    );
  }
  Widget _buildBeansGrid() {
    if (filteredBeans.isEmpty) {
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
            final bean = filteredBeans[index];

            return GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddBeanScreen(existingBean: bean),
                  ),
                );
                if (mounted) refreshBeans();
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.brown.shade100,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        ),
                        child: Icon(Icons.coffee_rounded, size: 48, color: Colors.brown.shade400),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              bean.brand,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bean.country,
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
          childCount: filteredBeans.length,
        ),
      ),
    );
  }

  // Function to build the Brew List
  // Function to build the Brew List
    Widget _buildBrewsList() {
    if (filteredBrews.isEmpty) {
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
          final brew = filteredBrews[index];
          final matchingBean = myBeans.where((b) => b.id == brew.beanId).firstOrNull;
          final beanName = matchingBean != null ? matchingBean.brand : 'Unknown Bean';
          final brewRating = myRatings.where((r) => r.brewId == brew.id).firstOrNull;

          // Safe Date and Time extraction
          String currentDate = 'Unknown Date';
          String timeString = '';
          if (brew.date != null) {
            final dateStr = brew.date!.toString();
            if (dateStr.length >= 16) {
              currentDate = dateStr.substring(0, 10);
              timeString = dateStr.substring(11, 16);
            }
          }

          // Check if this card needs a timeline date header above it
          bool showSeparator = false;
          if (index == 0) {
            showSeparator = true;
          } else {
            final previousBrew = filteredBrews[index - 1];
            String previousDate = 'Unknown Date';
            if (previousBrew.date != null) {
              final prevDateStr = previousBrew.date!.toString();
              if (prevDateStr.length >= 10) {
                previousDate = prevDateStr.substring(0, 10);
              }
            }
            if (currentDate != previousDate) {
              showSeparator = true;
            }
          }

          Widget brewCard = Card(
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
                  String gramsText = '${brew.coffeeGrams ?? 0}g in';
                  if (brew.waterGrams != null) {
                    gramsText += ' • ${brew.waterGrams}g water';
                  } else if (brew.yieldGrams != null) {
                    gramsText += ' • ${brew.yieldGrams}g out';
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(gramsText),
                      if (_equipmentByBrew[brew.id] != null)
                        Text(_equipmentByBrew[brew.id]!.join(', '), style: const TextStyle(fontSize: 12, color: Colors.brown)),
                      if (timeString.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(timeString, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ],
                  );
                },
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (brewRating != null)
                    Text(
                      '${brewRating.overallScore}/10',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                    ),
                  IconButton(
                    icon: const Icon(Icons.replay, color: Colors.brown),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AddBrewScreen(existingBrew: brew, isRepeat: true),
                        ),
                      );
                      if (mounted) refreshBeans();
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      brewRating != null ? Icons.star : Icons.star_border,
                      color: Colors.orange,
                    ),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AddRatingScreen(brew: brew, existingRating: brewRating),
                        ),
                      );
                      if (mounted) refreshBeans();
                    },
                  ),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => AddBrewScreen(existingBrew: brew)),
                );
                if (mounted) refreshBeans();
              },
            ),
          );

          if (showSeparator) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 24.0, right: 24.0, top: 24.0, bottom: 8.0),
                  child: Row(
                    children: [
                      Text(
                        currentDate,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(child: Divider()),
                    ],
                  ),
                ),
                brewCard,
              ],
            );
          }

          return brewCard;
        },
        childCount: filteredBrews.length,
      ),
    );
  }

    Widget _buildSearchAndFilterBar() {
    final methodOptions = ['All', 'Filter', 'Espresso', 'Cold Brew'];
    final beanOptions = ['All', 'Single Origin', 'Blend'];
    final currentOptions = _showingBeans ? beanOptions : methodOptions;
    final currentSelection = _showingBeans ? _selectedBeanFilter : _selectedMethodFilter;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        child: Column(
          children: [
            // Search Input Field
            TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: _showingBeans ? 'Search beans (brand, country)...' : 'Search brews (method, bean)...',
                prefixIcon: const Icon(Icons.search, size: 20, color: Colors.brown),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Horizontal Filter Chips
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: currentOptions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final option = currentOptions[index];
                  final isSelected = option == currentSelection;

                  return ChoiceChip(
                    label: Text(option),
                    selected: isSelected,
                    selectedColor: Colors.brown,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: isSelected ? Colors.brown : Colors.grey.shade300,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          if (_showingBeans) {
                            _selectedBeanFilter = option;
                          } else {
                            _selectedMethodFilter = option;
                          }
                        });
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
