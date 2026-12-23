// bank-zaida patch: DirectPay accepts a Zaida wallet number (8 digits starting 42),
// fixes the broken multi-line success notice string, adds BankApi + store wallet transfer.
import fs from 'node:fs';

const log = [];
let missing = 0;
function writeIf(p, s) { fs.writeFileSync(p, s); }
function must(p, from, to, label) {
  let s = fs.readFileSync(p, 'utf8');
  if (to && s.includes(to)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: ANCHOR MISSING'); missing++; return; }
  fs.writeFileSync(p, s.replace(from, () => to));
  log.push(label + ' :: ok');
}

const B2 = 'lib/screens/bankak2.dart';
let b2 = fs.readFileSync(B2, 'utf8');
const head = 'class _DirectPayTab extends StatefulWidget {';
const idx = b2.indexOf(head);
if (idx < 0) { log.push('bankak2 directpay class :: ANCHOR MISSING'); missing++; }
else {
  const newTail = String.raw`class _DirectPayTab extends StatefulWidget {
  const _DirectPayTab();

  @override
  State<_DirectPayTab> createState() => _DirectPayTabState();
}

const List<String> kZaidaBranches = [
  'الخرطوم',
  'أم درمان',
  'بحري',
  'القضارف سوق الصادر',
  'بورتسودان',
  'كسلا',
  'ود مدني',
  'الأبيض',
  'عطبرة',
  'نيالا',
  'دنقلا',
  'سنار',
  'كوستي',
  'شندي',
];

String zaidaBranchFor(String account) {
  var sum = 0;
  for (final ch in account.split('')) {
    final c = int.tryParse(ch);
    if (c != null) sum += c;
  }
  return kZaidaBranches[sum % kZaidaBranches.length];
}

class _DirectPayTabState extends State<_DirectPayTab> {
  final _accCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '249');
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _busy = false;
  String? _found;
  String _foundName = '';
  String _foundBranch = '';
  bool _foundWallet = false;
  String _err = '';
  String _from = '';

  @override
  void dispose() {
    _accCtrl.dispose();
    _phoneCtrl.dispose();
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _overlay(String label) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: ZColors.green)),
              const SizedBox(height: 14),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: ZColors.greenDark)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _lookup() async {
    final acc = digitsOnly(_accCtrl.text);
    final wallet = isZaidaWalletNo(acc);
    if (!wallet && acc.length != 6) {
      setState(() => _err = 'رقم الحساب 6 أرقام أو رقم المحفظة 8 أرقام يبدأ بـ42');
      return;
    }
    setState(() {
      _err = '';
      _found = null;
      _foundWallet = false;
    });
    _overlay('تحميل...');
    if (wallet) {
      final res = await BankApi.walletLookup(acc);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      if (res['ok'] == true) {
        final nm = (res['name'] ?? '').toString();
        setState(() {
          _found = acc;
          _foundWallet = true;
          _foundName = nm.isEmpty ? 'محفظة زايدة' : nm;
          _foundBranch = 'محفظة زايدة';
          _err = '';
        });
      } else if (res['error'] == 'not_found' || res['error'] == 'wallet_not_found') {
        setState(() => _err = 'رقم المحفظة مش موجود');
      } else if (res['error'] == 'invalid_wallet') {
        setState(() => _err = 'رقم المحفظة لازم 8 أرقام يبدأ بـ42');
      } else {
        setState(() => _err = 'ما قدرنا نتحقق من المحفظة — جرب مرة ثانية');
      }
      return;
    }
    final res = await BankApi.status(acc);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (res['ok'] == true) {
      final nm = (res['name'] ?? '').toString();
      setState(() {
        _found = acc;
        _foundWallet = false;
        _foundName = nm.isEmpty ? 'حساب بنك زايدة' : nm;
        _foundBranch = zaidaBranchFor(acc);
        _err = '';
      });
    } else if (res['error'] == 'not_found') {
      setState(() => _err = 'رقم الحساب غير موجود في بنك زايدة');
    } else {
      setState(() => _err = 'ما قدرنا نتحقق من الحساب — جرب مرة ثانية');
    }
  }

  void _cancel() {
    setState(() {
      _accCtrl.clear();
      _amtCtrl.clear();
      _noteCtrl.clear();
      _phoneCtrl.text = '249';
      _found = null;
      _foundName = '';
      _foundBranch = '';
      _foundWallet = false;
      _err = '';
    });
  }

  void _greenNotice(BuildContext ctx, String body) {
    final m = ScaffoldMessenger.of(ctx);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        backgroundColor: ZColors.green,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 7),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(body, style: const TextStyle(color: Colors.white, height: 1.6, fontSize: 13))),
          ],
        ),
      ),
    );
  }

  Future<void> _confirm() async {
    final store = StoreScope.read(context);
    final acc = _found ?? digitsOnly(_accCtrl.text);
    final wallet = _foundWallet || isZaidaWalletNo(acc);
    final amount = parseAmount(_amtCtrl.text);
    final notes = _noteCtrl.text.trim();
    if (wallet && !isZaidaWalletNo(acc)) {
      zSnack(context, 'رقم المحفظة لازم 8 أرقام يبدأ بـ42', error: true);
      return;
    }
    if (!wallet && acc.length != 6) {
      zSnack(context, 'رقم الحساب لازم 6 أرقام', error: true);
      return;
    }
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    setState(() => _busy = true);
    _overlay('معالجة...');
    String ref = '';
    String when = '';
    try {
      Txn tx;
      if (wallet) {
        tx = await store.transferToZaidaWallet(walletNo: acc, walletName: _foundName, amount: amount, note: notes);
      } else if (store.accounts.containsKey(acc)) {
        tx = await store.transferToZaida(toNumber: acc, amount: amount, note: notes);
      } else {
        tx = await store.transferToExternalZaida(toNumber: acc, toName: _foundName, amount: amount, note: notes);
      }
      ref = tx.reference;
      when = fmtDate(tx.date);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      final who = _foundName.isEmpty ? acc : _foundName;
      final lines = <String>[
        'تم التحويل بنجاح',
        'المبلغ: ' + fmtMoney(amount) + ' ج.س',
        'إلى: ' + who,
        wallet ? 'رقم المحفظة: ' + acc : 'رقم الحساب: ' + acc,
        wallet ? 'النوع: محفظة زايدة' : 'الفرع: ' + _foundBranch,
        if (notes.isNotEmpty) 'ملاحظات: ' + notes,
        'التاريخ: ' + when,
        'المرجع: ' + ref,
      ];
      _greenNotice(context, lines.join('\n'));
      _cancel();
    } on StoreException catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        zSnack(context, e.message, error: true);
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        zSnack(context, 'ما قدرنا نكمل التحويل — جرب مرة ثانية', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(label, style: const TextStyle(fontSize: 12, color: ZColors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = store.accounts.values.where((a) => a.status == 'approved').toList();
    final numbers = mine.map((a) => a.number).toList();
    if (_from.isEmpty && numbers.isNotEmpty) _from = numbers.first;
    final acc = _found;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _accCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: const InputDecoration(
                    labelText: 'رقم الحساب (6) أو رقم المحفظة (8)',
                    counterText: '',
                    prefixIcon: Icon(Icons.qr_code_2, color: ZColors.green),
                  ),
                ),
                if (_err.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_err, style: const TextStyle(fontSize: 12, color: ZColors.red, fontWeight: FontWeight.w700)),
                  ),
                const SizedBox(height: 10),
                FilledButton(onPressed: _busy ? null : _lookup, child: const Text('إرسال')),
              ],
            ),
          ),
          if (acc != null) ...[
            const SizedBox(height: 10),
            ZPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _foundWallet
                    ? [
                        _row('رقم المحفظة', acc),
                        _row('الاسم', _foundName),
                        _row('النوع', 'محفظة زايدة'),
                      ]
                    : [
                        _row('رقم الحساب', acc),
                        _row('الاسم', _foundName),
                        _row('نوع الحساب', 'حساب توفير'),
                        _row('الفرع', _foundBranch),
                      ],
              ),
            ),
            const SizedBox(height: 10),
            ZPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: numbers.contains(_from) ? _from : null,
                    decoration: const InputDecoration(labelText: 'اختر الحساب'),
                    items: [
                      for (final n in numbers) DropdownMenuItem(value: n, child: Text('حساب توفير — ' + n)),
                    ],
                    onChanged: (v) => setState(() => _from = v ?? _from),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: '249 - رقم الهاتف للرسالة النصية'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'أدخل المبلغ', suffixText: 'SDG'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(labelText: 'ملاحظات'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(onPressed: _busy ? null : _confirm, child: const Text('تأكيد')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(onPressed: _busy ? null : _cancel, child: const Text('إلغاء')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
`;
  b2 = b2.slice(0, idx) + newTail;
  writeIf(B2, b2);
  log.push('bankak2 directpay rewrite :: ok');
}

// --- store.dart: wallet helper + transfer method
must(
  'lib/store.dart',
  "const List<String> kIdTypes = ['جواز سفر', 'رقم وطني', 'رخصة قيادة', 'رقم قومي'];",
  "const List<String> kIdTypes = ['جواز سفر', 'رقم وطني', 'رخصة قيادة', 'رقم قومي'];\n\n/// رقم محفظة زايدة: 8 أرقام تبدأ بـ42\nbool isZaidaWalletNo(String no) => RegExp(r'^42\\d{6}$').hasMatch(no);",
  'store wallet helper'
);

const storeAnchor = `  Future<Txn> transferToZaida({required String toNumber, required double amount, String note = ''}) async {`;
const walletMethod = `  Future<Txn> transferToZaidaWallet({required String walletNo, required String walletName, required double amount, String note = ''}) async {
    final me = _active();
    final no = walletNo.replaceAll(RegExp(r'[^0-9]'), '');
    if (!isZaidaWalletNo(no)) throw StoreException('رقم المحفظة لازم 8 أرقام يبدأ بـ42');
    _checkAmount(me, amount);
    final ref = _ref();
    final res = await BankApi.walletDeposit(account: me.number, passwordHash: me.passwordHash, walletNo: no, sdg: amount, ref: ref);
    if (res['ok'] != true) {
      final e = (res['error'] ?? '').toString();
      if (e == 'insufficient_balance') throw StoreException('الرصيد ما يكفي');
      if (e == 'wallet_not_found' || e == 'not_found') throw StoreException('رقم المحفظة مش موجود');
      if (e == 'invalid_wallet') throw StoreException('رقم المحفظة لازم 8 أرقام يبدأ بـ42');
      if (e == 'amount_step') throw StoreException('المبلغ لازم يكون مضاعفات 10 ج.س (1 Z = 1000 ج.س)');
      if (e == 'wrong_password' || e == 'unauthorized') throw StoreException('انتهت الجلسة — سجّل الدخول مرة ثانية');
      if (e == 'account_not_active' || e == 'frozen') throw StoreException('الحساب موقوف — العمليات متوقفة حالياً');
      if (e == 'too_many_requests') throw StoreException('محاولات كثيرة — جرب بعد شوي');
      throw StoreException('ما قدرنا نكمل التحويل — جرب مرة ثانية');
    }
    final nb = res['balance'];
    if (nb is num) {
      me.balance = nb.toDouble();
    } else {
      me.balance -= amount;
    }
    final now = DateTime.now().toIso8601String();
    final who = walletName.isEmpty ? 'محفظة زايدة' : walletName;
    final out = Txn(id: _newId(), account: me.number, type: 'wallet_deposit', title: 'تحويل إلى محفظة زايدة — ' + who, amount: -amount, date: now, reference: ref);
    txns.insert(0, out);
    await _save();
    return out;
  }

`;
must('lib/store.dart', storeAnchor, walletMethod + storeAnchor, 'store wallet transfer');

// --- api.dart: wallet lookup + wallet deposit
must(
  'lib/api.dart',
  `  /// Pushes the local balance and pulls status / top-ups / freeze flag.
  static Future<Map<String, dynamic>> sync({required String account, required double balance}) {
    return _post('/api/zaida-sync', {'account': account, 'balance': balance});
  }
}`,
  `  /// Pushes the local balance and pulls status / top-ups / freeze flag.
  static Future<Map<String, dynamic>> sync({required String account, required double balance}) {
    return _post('/api/zaida-sync', {'account': account, 'balance': balance});
  }

  /// Owner name of a Zaida site wallet (8 digits starting 42).
  static Future<Map<String, dynamic>> walletLookup(String walletNo) {
    return _get('/api/zaida-wallet-lookup?walletNo=' + walletNo);
  }

  /// Sends SDG from the bank account to a Zaida site wallet (1 Z = 1000 SDG).
  static Future<Map<String, dynamic>> walletDeposit({
    required String account,
    required String passwordHash,
    required String walletNo,
    required double sdg,
    String ref = '',
  }) {
    return _post('/api/zaida-bank-wallet-deposit', {
      'account': account,
      'passwordHash': passwordHash,
      'walletNo': walletNo,
      'sdg': sdg,
      'ref': ref,
    }, timeoutSec: 35);
  }
}`,
  'api wallet methods'
);

// --- test: wallet number format
must(
  'test/store_test.dart',
  `    expect(store.sessionExpired, true);
  });
}`,
  `    expect(store.sessionExpired, true);
  });

  test('zaida wallet number format (8 digits starting 42)', () async {
    expect(isZaidaWalletNo('42123456'), true);
    expect(isZaidaWalletNo('42000001'), true);
    expect(isZaidaWalletNo('4212345'), false);
    expect(isZaidaWalletNo('52123456'), false);
    expect(isZaidaWalletNo('421234567'), false);
  });
}`,
  'test wallet format'
);

// --- build-apk.yml: release notes mention v1.0.6 features
must(
  '.github/workflows/build-apk.yml',
  `الجديد: خط Tajawal موحّد، شاشة افتتاح متحركة، شاشات بنكك الجديدة (تفاصيل الحساب، كشف الحساب، QR، الفواتير، الوقود، رصيد كاشي، خدمات أخرى، طلب الودائع، المعاملات السابقة، إدارة المستفيدين، التحويلات).`,
  `الجديد في هذا الإصدار: شاشة افتتاح بنمط بنكك، «دفع مباشر» بنفس خطوات بنكك (كارت المعلومات ثم النموذج ثم الإشعار الأخضر)، حفظ رقم الحساب بعد أول دخول، و«دفع مباشر» يقبل رقم محفظة زايدة (8 أرقام تبدأ بـ42) ويحوّل إليها (1 Z = 1000 ج.س).`,
  'release notes'
);

// --- pubspec: bump build number for the wallet build (versionName stays 1.0.6)
must('pubspec.yaml', 'version: 1.0.6+7', 'version: 1.0.6+8', 'pubspec version bump');

console.log(log.join('\n'));
if (missing) { console.error('MISSING ANCHORS: ' + missing); process.exit(1); }
