// Wire the second batch of Bankak screens, Tajawal font, no trial wording in pubspec.
import fs from 'node:fs';

const log = [];
let missing = 0;
function read(p) { return fs.readFileSync(p, 'utf8'); }
function must(p, from, to, label) {
  let s = read(p);
  if (to && s.includes(to)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: ANCHOR MISSING'); missing++; return; }
  fs.writeFileSync(p, s.replace(from, to));
  log.push(label + ' :: ok');
}

const B2 = 'lib/screens/bankak2.dart';
must(B2, `import 'bankak.dart';\n`, ``, 'bankak2: drop unused import');
must(B2, `await askAmount(context)`, `await askAmountZ(context)`, 'bankak2: askAmount helper');
must(B2, `builder: (_) => ZaidaBillerScreen(category: 'تحويل', direct: true)`, `builder: (_) => ZaidaSendToScreen(target: b.accountNumber)`, 'bankak2: send screen');

const ADD = `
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
        rows: [MapEntry('إلى حساب', widget.target), MapEntry('المبلغ', '\${fmtMoney(amount)} ج.س')],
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
                Text('إلى حساب: \${widget.target}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15), textDirection: TextDirection.rtl),
                const SizedBox(height: 14),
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
`;
let b2 = read(B2);
if (!b2.includes('class ZaidaSendToScreen')) {
  fs.writeFileSync(B2, b2 + ADD);
  log.push('bankak2: helpers appended');
} else {
  log.push('bankak2: helpers :: already');
}

const HOME = 'lib/screens/home.dart';
must(HOME, `import 'bankak.dart';`, `import 'bankak.dart';\nimport 'bankak2.dart';`, 'home: import bankak2');
must(HOME, `onTap: () => _open(const TransfersScreen())`, `onTap: () => _open(const ZaidaTransfersScreen())`, 'home: transfers');
must(HOME, `label: 'طلب الودائع الاستثمارية', onTap: () => _open(const DepositsScreen())`, `label: 'طلب الودائع الاستثمارية', onTap: () => _open(const ZaidaDepositRequestScreen())`, 'home: deposits');
must(HOME, `label: 'إدارة المستفيدين', onTap: () => _open(const BeneficiariesScreen())`, `label: 'إدارة المستفيدين', onTap: () => _open(const ZaidaBeneficiariesManageScreen())`, 'home: beneficiaries');
must(HOME, `label: 'المعاملات السابقة', onTap: () => _open(const TransactionsScreen())`, `label: 'المعاملات السابقة', onTap: () => _open(const ZaidaHistoryScreen())`, 'home: history');
must(
  HOME,
  `                  ZTileButton(icon: Icons.receipt_long, label: 'دفع فواتير', onTap: () => _open(const ZaidaBillsScreen())),`,
  `                  ZTileButton(icon: Icons.receipt_long, label: 'دفع فواتير', onTap: () => _open(const ZaidaBillsScreen())),\n                  ZTileButton(icon: Icons.wallet, label: 'رصيد كاشي', onTap: () => _open(const ZaidaKashiScreen())),\n                  ZTileButton(icon: Icons.local_gas_station_outlined, label: 'الوقود', onTap: () => _open(const ZaidaFuelScreen())),\n                  ZTileButton(icon: Icons.more_horiz, label: 'خدمات أخرى', onTap: () => _open(const ZaidaOtherServicesScreen())),`,
  'home: new tiles',
);

must('pubspec.yaml', `description: "بنك زايدة — Zaida Bank (نسخة تجريبية)"`, `description: "بنك زايدة — Zaida Bank"`, 'pubspec: description');
must('pubspec.yaml', `version: 1.0.3+4`, `version: 1.0.4+5`, 'pubspec: version 1.0.4+5');
must(
  'pubspec.yaml',
  `    - assets/models/anti_spoof.tflite`,
  `    - assets/models/anti_spoof.tflite\n  fonts:\n    - family: Tajawal\n      fonts:\n        - asset: assets/fonts/Tajawal-Regular.ttf\n        - asset: assets/fonts/Tajawal-Bold.ttf\n          weight: 700\n        - asset: assets/fonts/Tajawal-ExtraBold.ttf\n          weight: 800`,
  'pubspec: Tajawal font',
);

must('lib/ui.dart', `  final base = ThemeData(\n    useMaterial3: true,`, `  final base = ThemeData(\n    useMaterial3: true,\n    fontFamily: 'Tajawal',`, 'ui: fontFamily');

console.log(log.join('\n'));
console.log('missing=' + missing);
if (missing > 0) process.exit(2);
