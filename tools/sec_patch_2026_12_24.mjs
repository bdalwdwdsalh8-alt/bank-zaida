// Security patch 2026-12-24: server-authoritative balance + daily-limit messages + no backup/cleartext
// Run: node tools/sec_patch_2026_12_24.mjs  (from repo root)
import fs from 'node:fs';

function rep(file, pairs) {
  let s = fs.readFileSync(file, 'utf8');
  for (const [a, b] of pairs) {
    if (!s.includes(a)) throw new Error('anchor not found in ' + file + ': ' + a.slice(0, 80).replace(/\n/g, ' / '));
    s = s.split(a).join(b);
  }
  fs.writeFileSync(file, s);
  console.log('patched', file);
}
const L = (...xs) => xs.join('\n');

// 1) lib/api.dart: status() with optional passwordHash; sync() requires passwordHash, no balance sent
rep('lib/api.dart', [
  [
    L(
      "  /// Current status of an account: pending / approved / rejected / banned.",
      "  static Future<Map<String, dynamic>> status(String account) {",
      "    return _get('/api/zaida-status?account=$account');",
      "  }",
    ),
    L(
      "  /// Current status of an account: pending / approved / rejected / banned.",
      "  /// With [passwordHash] the server also returns balance, top-up total and the daily limit.",
      "  static Future<Map<String, dynamic>> status(String account, {String passwordHash = ''}) {",
      "    if (passwordHash.isEmpty) return _get('/api/zaida-status?account=$account');",
      "    return _post('/api/zaida-status', {'account': account, 'passwordHash': passwordHash});",
      "  }",
    ),
  ],
  [
    L(
      "  /// Pushes the local balance and cards, and pulls status / top-ups / freeze flag.",
      "  static Future<Map<String, dynamic>> sync({required String account, required double balance, List<Map<String, dynamic>> cards = const []}) {",
      "    return _post('/api/zaida-sync', {",
      "      'account': account,",
      "      'balance': balance,",
      "      if (cards.isNotEmpty) 'cards': cards,",
      "    });",
      "  }",
    ),
    L(
      "  /// Pulls status / balance / top-ups / freeze flag. The server balance is authoritative:",
      "  /// the server ignores any balance the app sends, so none is sent.",
      "  static Future<Map<String, dynamic>> sync({required String account, required String passwordHash, List<Map<String, dynamic>> cards = const []}) {",
      "    return _post('/api/zaida-sync', {",
      "      'account': account,",
      "      'passwordHash': passwordHash,",
      "      if (cards.isNotEmpty) 'cards': cards,",
      "    });",
      "  }",
    ),
  ],
]);

// 2) lib/store.dart: send the password hash with status/sync; map new server errors
rep('lib/store.dart', [
  [
    "final res = await BankApi.sync(account: number, balance: acc.balance, cards: mine);",
    "final res = await BankApi.sync(account: number, passwordHash: acc.passwordHash, cards: mine);",
  ],
  [
    "    final res = await BankApi.status(number);",
    "    final res = await BankApi.status(number, passwordHash: acc.passwordHash);",
  ],
  [
    "      if (e == 'insufficient_balance') throw StoreException('الرصيد ما يكفي');",
    L(
      "      if (e == 'insufficient_balance') throw StoreException('الرصيد ما يكفي');",
      "      if (e == 'daily_limit') {",
      "        final rem = res['remaining'];",
      "        throw StoreException(rem is num ? 'تجاوزت الحد اليومي 3,000,000 ج.س — المتبقي اليوم ${rem.toStringAsFixed(0)} ج.س' : 'تجاوزت الحد اليومي 3,000,000 ج.س');",
      "      }",
      "      if (e == 'amount_too_large') throw StoreException('أقصى مبلغ للعملية الواحدة 3,000,000 ج.س');",
      "      if (e == 'duplicate_ref') throw StoreException('نفس العملية اتسجلت — جرب رقم مرجع جديد');",
    ),
  ],
]);

// 3) AndroidManifest: no backup, no cleartext traffic
rep('android/app/src/main/AndroidManifest.xml', [
  [
    L(
      '    <application',
      '        android:label="زايدة"',
      '        android:name="${applicationName}"',
      '        android:icon="@mipmap/ic_launcher">',
    ),
    L(
      '    <application',
      '        android:label="زايدة"',
      '        android:name="${applicationName}"',
      '        android:icon="@mipmap/ic_launcher"',
      '        android:allowBackup="false"',
      '        android:fullBackupContent="false"',
      '        android:usesCleartextTraffic="false">',
    ),
  ],
]);

// 4) version bump + splash label
rep('pubspec.yaml', [['version: 1.0.8+11', 'version: 1.0.9+11']].map((p) => [
  fs.readFileSync('pubspec.yaml', 'utf8').includes(p[0]) ? p[0] : p[0].replace('+11', '+10'),
  'version: 1.0.9+11',
]));
rep('lib/main.dart', [["Text('v1.0.8'", "Text('v1.0.9'"]]);
console.log('ALL PATCHES APPLIED');
