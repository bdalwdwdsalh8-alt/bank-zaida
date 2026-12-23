import fs from 'node:fs';

const log = [];
let missing = 0;
function read(p) { return fs.readFileSync(p, 'utf8'); }
function must(p, from, to, label) {
  let s = read(p);
  if (to && s.includes(to) && !s.includes(from)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: ANCHOR MISSING'); missing++; return; }
  fs.writeFileSync(p, s.replace(from, to));
  log.push(label + ' :: ok');
}

/* ---------- A) store: transfer to a remote Zaida Bank account ---------- */
const STORE = 'lib/store.dart';
const STORE_MARK = '  Future<Txn> transferToZaida(';
const STORE_NEW = `  Future<Txn> transferToExternalZaida({required String toNumber, required String toName, required double amount, String note = ''}) async {
    final me = _active();
    if (toNumber == me.number) throw StoreException('ما تقدر تحوّل لنفس الحساب');
    _checkAmount(me, amount);
    me.balance -= amount;
    final ref = _ref();
    final now = DateTime.now().toIso8601String();
    final who = toName.isEmpty ? toNumber : toName;
    final out = Txn(id: _newId(), account: me.number, type: 'transfer_out', title: 'تحويل إلى ' + who, amount: -amount, date: now, reference: ref);
    txns.insert(0, out);
    await _save();
    return out;
  }

`;
if (read(STORE).includes('transferToExternalZaida')) {
  log.push('store: external transfer :: already');
} else {
  must(STORE, STORE_MARK, STORE_NEW + STORE_MARK, 'store: external transfer');
}

/* ---------- B) bankak2.dart: direct pay flow like Bankak ---------- */
const B2 = 'lib/screens/bankak2.dart';
let b2 = read(B2);
const cutAt = b2.indexOf('class _DirectPayTab extends StatefulWidget');
if (cutAt < 0) { log.push('bankak2: direct pay anchor MISSING'); missing++; } else {
  b2 = b2.slice(0, cutAt);
  const NEW = `class _DirectPayTab extends StatefulWidget {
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
    if (acc.length != 6) {
      setState(() => _err = 'رقم الحساب لازم 6 أرقام');
      return;
    }
    setState(() {
      _err = '';
      _found = null;
    });
    _overlay('تحميل...');
    final res = await BankApi.status(acc);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (res['ok'] == true) {
      final nm = (res['name'] ?? '').toString();
      setState(() {
        _found = acc;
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
    final amount = parseAmount(_amtCtrl.text);
    final notes = _noteCtrl.text.trim();
    if (acc.length != 6) {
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
      if (store.accounts.containsKey(acc)) {
        tx = await store.transferToZaida(toNumber: acc, amount: amount, note: notes);
      } else {
        tx = await store.transferToExternalZaida(toNumber: acc, toName: _foundName, amount: amount, note: notes);
      }
      ref = tx.reference;
      when = fmtDate(tx.date);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      final body = 'تم التحويل بنجاح\nالمبلغ: ' + fmtMoney(amount) + ' ج.س\nإلى: ' + (_foundName.isEmpty ? acc : _foundName) + '\nرقم الحساب: ' + acc + '\nالفرع: ' + _foundBranch + (notes.isEmpty ? '' : '\nملاحظات: ' + notes) + '\nالتاريخ: ' + when + '\nالمرجع: ' + ref;
      _greenNotice(context, body);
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
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'رقم الحساب (6 أرقام)',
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
                children: [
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
  b2 = b2 + NEW;
  if (!b2.includes("import '../api.dart';")) {
    b2 = b2.replace("import '../store.dart';", "import '../api.dart';\nimport '../store.dart';");
  }
  fs.writeFileSync(B2, b2);
  log.push('bankak2: direct pay flow :: ok');
}

/* ---------- C) auth.dart: remember the account number ---------- */
const AUTH = 'lib/screens/auth.dart';
if (!read(AUTH).includes('package:shared_preferences/shared_preferences.dart')) {
  must(AUTH, "import 'package:flutter/services.dart';", "import 'package:flutter/services.dart';\nimport 'package:shared_preferences/shared_preferences.dart';", 'auth: prefs import');
}
const INIT_NEW = `  @override
  void initState() {
    super.initState();
    _loadSavedAccount();
  }

  Future<void> _loadSavedAccount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('zaida_last_account') ?? '';
      if (saved.isNotEmpty && mounted && _idCtrl.text.isEmpty) {
        setState(() => _idCtrl.text = saved);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _idCtrl.dispose();`;
const INIT_OLD = `  @override
  void dispose() {
    _idCtrl.dispose();`;
if (read(AUTH).includes('_loadSavedAccount')) {
  log.push('auth: prefill :: already');
} else {
  must(AUTH, INIT_OLD, INIT_NEW, 'auth: prefill on open');
  must(
    AUTH,
    `      final acc = store.verifyCredentials(id, pw);`,
    `      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('zaida_last_account', id);
      } catch (_) {}
      final acc = store.verifyCredentials(id, pw);`,
    'auth: save on login',
  );
}

/* ---------- D) remove any remaining «تجريبي» in lib/ ---------- */
function walk(d) {
  let out = [];
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = d + '/' + e.name;
    if (e.isDirectory()) out = out.concat(walk(p));
    else if (e.name.endsWith('.dart')) out.push(p);
  }
  return out;
}
const hits = [];
for (const f of walk('lib')) {
  let s = fs.readFileSync(f, 'utf8');
  if (!s.includes('تجريبي')) continue;
  hits.push(f);
  s = s.replace(/\s*\(نسخة تجريبية\)/g, '').replace(/نسخة تجريبية/g, 'نسخة').replace(/تجريبي/g, '');
  s = s.replace(/  +/g, ' ');
  fs.writeFileSync(f, s);
}
log.push('trial wording files: ' + (hits.length ? hits.join(', ') : 'none'));

console.log(log.join('\n'));
console.log('missing=' + missing);
if (missing > 0) process.exit(2);
