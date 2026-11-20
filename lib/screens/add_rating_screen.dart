import 'package:flutter/material.dart';
import '../models/brew.dart';
import '../models/taste_rating.dart';
import '../database/database_helper.dart';

class AddRatingScreen extends StatefulWidget {
  final Brew brew; 
  final TasteRating? existingRating; // In case we want to edit a past rating

  const AddRatingScreen({super.key, required this.brew, this.existingRating});

  @override
  State<AddRatingScreen> createState() => _AddRatingScreenState();
}

class _AddRatingScreenState extends State<AddRatingScreen> {
  // 1-10 Sliders
  double _overallScore = 5;
  double _acidity = 5;
  double _sweetness = 5;
  double _bitterness = 5;
  double _body = 5;
  double _strength = 5;

  // Yes/No Toggles
  bool _isFavourite = false;
  bool _hasMilk = false;

  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // If editing an existing rating, load its data here
    if (widget.existingRating != null) {
      final rating = widget.existingRating!;
      _overallScore = rating.overallScore.toDouble();
      _acidity = rating.acidity?.toDouble() ?? 5;
      _sweetness = rating.sweetness?.toDouble() ?? 5;
      _bitterness = rating.bitterness?.toDouble() ?? 5;
      _body = rating.body?.toDouble() ?? 5;
      _strength = rating.strength?.toDouble() ?? 5;
      _isFavourite = rating.favourite == 1; // SQLite uses 1 for true
      _hasMilk = rating.milk == 1;
      _notesController.text = rating.notes ?? '';
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }
  // A helper function to quickly build slider rows
  Widget _buildTasteSlider(String label, double value, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${value.toInt()}', // Displays "Acidity: 7"
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Slider(
          value: value,
          min: 1,
          max: 10,
          divisions: 9, // Creates distinct "snapping" points for 1-10
          activeColor: Colors.brown,
          onChanged: onChanged,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rate Brew'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildTasteSlider('Overall Score', _overallScore, (val) => setState(() => _overallScore = val)),
          _buildTasteSlider('Acidity', _acidity, (val) => setState(() => _acidity = val)),
          _buildTasteSlider('Sweetness', _sweetness, (val) => setState(() => _sweetness = val)),
          _buildTasteSlider('Bitterness', _bitterness, (val) => setState(() => _bitterness = val)),
          _buildTasteSlider('Body', _body, (val) => setState(() => _body = val)),
          _buildTasteSlider('Strength', _strength, (val) => setState(() => _strength = val)),
        
        SwitchListTile(
            title: const Text('Has Milk'),
            value: _hasMilk,
            onChanged: (bool newValue) {
              setState(() {
                _hasMilk = newValue;
              });
            },
          ),

          SwitchListTile(
            title: const Text('It is one of my favourites'),
            value: _isFavourite,
            onChanged: (bool newValue) {
              setState(() {
                _isFavourite = newValue;
              });
            },
          ),
        const SizedBox(height: 16),
          
          // The Notes TextField
          TextField(
            controller: _notesController,
            maxLines: 3, // Makes it a larger text box for detailed notes
            decoration: const InputDecoration(
              labelText: 'Tasting Notes',
              border: OutlineInputBorder(), // Gives it a clean border
            ),
          ),
          const SizedBox(height: 32),

          // The Save Button
          ElevatedButton(
            onPressed: () async {
              if (widget.brew.id == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cannot rate an unsaved brew')),
                );
                return;
              }
              // Package everything into a TasteRating object
              final newRating = TasteRating(
                id: widget.existingRating?.id,
                brewId: widget.brew.id!, // Links this rating directly to the specific brew!
                overallScore: _overallScore.toInt(),
                acidity: _acidity.toInt(),
                sweetness: _sweetness.toInt(),
                bitterness: _bitterness.toInt(),
                body: _body.toInt(),
                strength: _strength.toInt(),
                milk: _hasMilk ? 1 : 0,
                favourite: _isFavourite ? 1 : 0,
                // No input fields for these yet; keep them so editing does not erase them
                aftertaste: widget.existingRating?.aftertaste,
                flavorTaste: widget.existingRating?.flavorTaste,
                notes: _notesController.text.isEmpty ? null : _notesController.text,
              );

              // Save or Update in SQLite
              if (widget.existingRating == null) {
                await DatabaseHelper.instance.insertTasteRating(newRating);
              } else {
                await DatabaseHelper.instance.updateTasteRating(newRating);
              }

              if (context.mounted) {
                Navigator.pop(context); // Go back after saving
              }
            },
            child: Text(widget.existingRating == null ? 'Save Rating' : 'Update Rating'),
          ),
        ],
      ),
    );
  }
}