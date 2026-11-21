import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../brew_stats.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';

// "Bought it again": asks for the new bag's roast date and saves a fresh bag of the same coffee.
// The finished bag keeps its brews; the new one starts empty. Returns the new bag's id, or null if cancelled.
// The new bag follows the newest bag of this coffee, so bags stay in one line (1 -> 2 -> 3).
bool _busy = false; // a second quick tap is ignored while the first is still asking

Future<int?> buyAgain(BuildContext context, Bean finished, List<Bean> beans) async {
  if (_busy) return null;
  _busy = true;
  try {
    return await _buyAgain(context, finished, beans);
  } finally {
    _busy = false;
  }
}

Future<int?> _buyAgain(BuildContext context, Bean finished, List<Bean> beans) async {
  final latestId = currentBagId(finished.id, beans);
  final latest = beans.where((b) => b.id == latestId).firstOrNull ?? finished;
  if (latest.isFinished == 0) {
    // A newer bag is already on the shelf (e.g. the button was tapped twice).
    final roasted = DateTime.tryParse(latest.roastDate);
    final add = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('You already have a newer bag'),
        content: Text('A bag of this coffee${roasted == null ? '' : ' roasted ${DateFormat('d MMM').format(roasted)}'} '
            'is on your shelf. Add another bag anyway?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add another')),
        ],
      ),
    );
    if (add != true || !context.mounted) return null;
  }
  final now = DateTime.now();
  final roast = await showDatePicker(
    context: context,
    helpText: 'Roast date of the new bag',
    initialDate: now,
    firstDate: DateTime(now.year - 2),
    lastDate: now,
  );
  if (roast == null) return null;
  return DatabaseHelper.instance.insertBean(latest.nextBag(roast));
}
