import 'package:flutter/material.dart';

// Asks for a short name (a flavour, a process...) and returns it tidied: trimmed, single spaces,
// no commas (they separate values in storage), first letter capital. Null when cancelled or empty.
Future<String?> showAddTextDialog(BuildContext context, {required String title, required String hint}) async {
  final typed = await showDialog<String>(context: context, builder: (_) => _AddTextDialog(title: title, hint: hint));
  final name = (typed ?? '').replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (name.isEmpty) return null;
  return name[0].toUpperCase() + name.substring(1);
}

// Owns its text controller, so it is freed only after the dialog's closing animation has finished.
class _AddTextDialog extends StatefulWidget {
  const _AddTextDialog({required this.title, required this.hint});

  final String title, hint;

  @override
  State<_AddTextDialog> createState() => _AddTextDialogState();
}

class _AddTextDialogState extends State<_AddTextDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _ctrl.text), child: const Text('Add')),
      ],
    );
  }
}
