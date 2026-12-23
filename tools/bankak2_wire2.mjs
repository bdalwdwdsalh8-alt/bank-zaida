import fs from 'node:fs';

const log = [];
let missing = 0;
function must(p, from, to, label) {
  let s = fs.readFileSync(p, 'utf8');
  if (to && s.includes(to)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: ANCHOR MISSING'); missing++; return; }
  fs.writeFileSync(p, s.replace(from, to));
  log.push(label + ' :: ok');
}

const B2 = 'lib/screens/bankak2.dart';
must(B2, "import 'bankak.dart';\n", '', 'bankak2: drop import');
must(B2, "import 'common.dart';", "import 'common.dart';\nimport 'bankak2_extra.dart';", 'bankak2: import extra');
must(B2, 'await askAmount(context)', 'await askAmountZ(context)', 'bankak2: askAmount');
must(B2, "builder: (_) => ZaidaBillerScreen(category: 'تحويل', direct: true)", 'builder: (_) => ZaidaSendToScreen(target: b.accountNumber)', 'bankak2: send screen');

const HOME = 'lib/screens/home.dart';
must(HOME, "import 'bankak.dart';", "import 'bankak.dart';\nimport 'bankak2.dart';", 'home: import');
must(HOME, 'onTap: () => _open(const TransfersScreen())', 'onTap: () => _open(const ZaidaTransfersScreen())', 'home: transfers');
must(HOME, "label: 'طلب الودائع الاستثمارية', onTap: () => _open(const DepositsScreen())", "label: 'طلب الودائع الاستثمارية', onTap: () => _open(const ZaidaDepositRequestScreen())", 'home: deposits');
must(HOME, "label: 'إدارة المستفيدين', onTap: () => _open(const BeneficiariesScreen())", "label: 'إدارة المستفيدين', onTap: () => _open(const ZaidaBeneficiariesManageScreen())", 'home: beneficiaries');
must(HOME, "label: 'المعاملات السابقة', onTap: () => _open(const TransactionsScreen())", "label: 'المعاملات السابقة', onTap: () => _open(const ZaidaHistoryScreen())", 'home: history');
const bills = "                  ZTileButton(icon: Icons.receipt_long, label: 'دفع فواتير', onTap: () => _open(const ZaidaBillsScreen())),";
const extra =
  bills +
  "\n                  ZTileButton(icon: Icons.wallet, label: 'رصيد كاشي', onTap: () => _open(const ZaidaKashiScreen()))," +
  "\n                  ZTileButton(icon: Icons.local_gas_station_outlined, label: 'الوقود', onTap: () => _open(const ZaidaFuelScreen()))," +
  "\n                  ZTileButton(icon: Icons.more_horiz, label: 'خدمات أخرى', onTap: () => _open(const ZaidaOtherServicesScreen())),";
must(HOME, bills, extra, 'home: extra tiles');

must('pubspec.yaml', 'description: "بنك زايدة — Zaida Bank (نسخة تجريبية)"', 'description: "بنك زايدة — Zaida Bank"', 'pubspec: desc');
must('pubspec.yaml', 'version: 1.0.3+4', 'version: 1.0.4+5', 'pubspec: version');
const fontBlock =
  '    - assets/models/anti_spoof.tflite\n' +
  '  fonts:\n' +
  '    - family: Tajawal\n' +
  '      fonts:\n' +
  '        - asset: assets/fonts/Tajawal-Regular.ttf\n' +
  '        - asset: assets/fonts/Tajawal-Bold.ttf\n' +
  '          weight: 700\n' +
  '        - asset: assets/fonts/Tajawal-ExtraBold.ttf\n' +
  '          weight: 800';
must('pubspec.yaml', '    - assets/models/anti_spoof.tflite', fontBlock, 'pubspec: fonts');

must('lib/ui.dart', '  final base = ThemeData(\n    useMaterial3: true,', "  final base = ThemeData(\n    useMaterial3: true,\n    fontFamily: 'Tajawal',", 'ui: fontFamily');

console.log(log.join('\n'));
console.log('missing=' + missing);
if (missing > 0) process.exit(2);
