import 'package:flutter/material.dart';

import '../main.dart';
import '../ui.dart';

/// Prompts for an amount and returns it, or null when cancelled.
Future<double?> askAmountDialog(BuildContext context, {String title = 'المبلغ', String label = 'المبلغ (ج.س)', String initial = ''}) async {
  final ctrl = TextEditingController(text: initial);
  final result = await showDialog<double>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, parseAmount(ctrl.text)), child: const Text('تأكيد')),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

/// Shows a confirmation with the main facts; returns true when confirmed.
Future<bool> confirmSheet(BuildContext context, String title, List<MapEntry<String, String>> rows) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(e.key, style: const TextStyle(color: ZColors.grey, fontSize: 13)),
                  const Spacer(),
                  Flexible(child: Text(e.value, textAlign: TextAlign.left, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                ],
              ),
            ),
          const SizedBox(height: 6),
          const Text('نسخة تجريبية — لا عملية حقيقية', style: TextStyle(color: ZColors.grey, fontSize: 11)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return r ?? false;
}

/// Simple text prompt dialog.
Future<String?> textPromptDialog(BuildContext context, {required String title, required String label, String initial = '', bool numeric = false}) async {
  final ctrl = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('تأكيد')),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

Future<void> runSafe(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) zSnack(context, e.toString().replaceFirst('StoreException: ', ''), error: true);
  }
}
