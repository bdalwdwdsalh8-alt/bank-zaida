import 'package:flutter/material.dart';

import '../main.dart';
import '../store.dart';
import '../ui.dart';
import 'common.dart';

Future<double?> askAmountZ(BuildContext context) async {
  final ctrl = TextEditingController();
  final res = await showDialog<double>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('المبلغ (ج.س)'),
      content: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'المبلغ'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, parseAmount(ctrl.text)), child: const Text('تأكيد')),
      ],
    ),
  );
  return res;
}

class ZaidaSendToScreen extends StatefulWidget {
  const ZaidaSendToScreen({super.key, required this.target});

  final String target;

  @override
  State<ZaidaSendToScreen> createState() => _ZaidaSendToScreenState();
}

class _ZaidaSendToScreenState extends State<ZaidaSendToScreen> {
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final tx = await store.transferToZaida(toNumber: widget.target, amount: amount);
      if (!mounted) return;
      await showReceipt(
        context,
        title: 'تم التحويل',
        rows: [
          MapEntry('إلى حساب', widget.target),
          MapEntry('المبلغ', fmtMoney(amount) + ' ج.س'),
        ],
        reference: tx.reference,
      );
      if (mounted) Navigator.of(context).pop();
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تحويل')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('إلى حساب: ' + widget.target, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                ),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'المبلغ (ج.س)'),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _send, child: const Text('تحويل')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
