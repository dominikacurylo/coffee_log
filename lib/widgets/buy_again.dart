import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/bean.dart';

// "Bought it again": asks for the new bag's roast date and saves a fresh bag of the same coffee.
// The finished bag keeps its brews; the new one starts empty. Returns the new bag's id, or null if cancelled.
Future<int?> buyAgain(BuildContext context, Bean finished) async {
  final now = DateTime.now();
  final roast = await showDatePicker(
    context: context,
    helpText: 'Roast date of the new bag',
    initialDate: now,
    firstDate: DateTime(now.year - 2),
    lastDate: now,
  );
  if (roast == null) return null;
  return DatabaseHelper.instance.insertBean(finished.nextBag(roast));
}
