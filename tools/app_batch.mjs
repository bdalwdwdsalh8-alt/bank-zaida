// Bank-zaida app batch: recovery flow, 6-digit accounts, no face-login button, splash.
import fs from 'node:fs';

const log = [];
function read(p) { return fs.readFileSync(p, 'utf8'); }
function must(p, from, to, label) {
  let s = read(p);
  if (s.includes(to)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: ANCHOR MISSING'); return; }
  fs.writeFileSync(p, s.replace(from, to));
  log.push(label + ' :: ok');
}
function cut(p, startAnchor, endAnchor, replacement, label) {
  let s = read(p);
  const i = s.indexOf(startAnchor);
  if (i < 0) { log.push(label + ' :: START MISSING'); return; }
  const j = s.indexOf(endAnchor, i + startAnchor.length);
  if (j < 0) { log.push(label + ' :: END MISSING'); return; }
  fs.writeFileSync(p, s.slice(0, i) + replacement + s.slice(j));
  log.push(label + ' :: ok');
}

// ---- api.dart ----
const API_ADD = `  /// Sends an account-recovery request (face photo) to the owner for approval.
  static Future<Map<String, dynamic>> forgotPassword({required String account, required String facePhoto, String faceId = '', double liveness = 0}) {
    return _post('/api/zaida-forgot', {
      'account': account,
      'facePhoto': facePhoto,
      'faceId': faceId,
      'liveness': liveness,
    }, timeoutSec: 45);
  }

  /// Sets a new password after the owner approved the recovery request.
  static Future<Map<String, dynamic>> resetPassword({required String account, required String passwordHash}) {
    return _post('/api/zaida-reset', {'account': account, 'passwordHash': passwordHash});
  }

`;
must('lib/api.dart', '  /// Pushes the local balance and pulls status / top-ups / freeze flag.', API_ADD + '  /// Pushes the local balance and pulls status / top-ups / freeze flag.', 'api: recovery methods');

// ---- store.dart ----
must('lib/store.dart', '  if (d.length == 16) return d;', '  if (d.length == 6) return d;', 'store: 6-digit identifier');
const GEN_FROM = `      final sb = StringBuffer('2491');\n      for (var i = 0; i < 12; i++) {\n        sb.write(rnd.nextInt(10));\n      }`;
const GEN_TO = `      final sb = StringBuffer();\n      sb.write(1 + rnd.nextInt(9));\n      for (var i = 0; i < 5; i++) {\n        sb.write(rnd.nextInt(10));\n      }`;
must('lib/store.dart', GEN_FROM, GEN_TO, 'store: 6-digit generation');
const STORE_ADD = `  /// Recovery: send face photo + account to the owner through the bot.
  Future<Map<String, dynamic>> requestPasswordReset({required String accountNumber, required String facePhoto, String faceId = '', double liveness = 0}) {
    return BankApi.forgotPassword(account: accountNumber, facePhoto: facePhoto, faceId: faceId, liveness: liveness);
  }

  /// Recovery: set the new password once the owner approved (server enforces it).
  Future<void> applyNewPassword({required String accountNumber, required String newPassword}) async {
    if (newPassword.length < 4) throw StoreException('كلمة المرور الجديدة لازم 4 خانات على الأقل');
    final hash = hashPassword(newPassword);
    final res = await BankApi.resetPassword(account: accountNumber, passwordHash: hash);
    if (res['ok'] != true) {
      final e = res['error'];
      if (e == 'pending_approval') throw StoreException('الطلب لسا ناطر موافقة الإدارة');
      if (e == 'rejected') throw StoreException('الإدارة رفضت طلب الاستعادة');
      if (e == 'already_done') throw StoreException('تم تعيين كلمة المرور — سجّل الدخول');
      if (e == 'approval_expired') throw StoreException('مضى وقت الموافقة — اطلب الاستعادة من جديد');
      if (e == 'not_found') throw StoreException('رقم الحساب غير موجود');
      throw StoreException('ما قدرنا نحدد كلمة المرور — حاول مرة ثانية');
    }
    final acc = accounts[accountNumber];
    if (acc != null) {
      acc.passwordHash = hash;
      await _save();
    }
  }

`;
must('lib/store.dart', '  Future<void> markFaceEnrolled(String number,', STORE_ADD + '  Future<void> markFaceEnrolled(String number,', 'store: recovery methods');

// ---- auth.dart ----
cut('lib/screens/auth.dart', '  Future<void> _faceLogin() async {', '  Future<void> _shareDialog() async {', '', 'auth: drop _faceLogin');
cut(
  'lib/screens/auth.dart',
  '                      const SizedBox(height: 10),\n                      SizedBox(\n                        width: double.infinity,\n                        child: OutlinedButton.icon(\n                          onPressed: _busy ? null : _faceLogin,',
  '                      const SizedBox(height: 6),\n                      Row(',
  '',
  'auth: drop face-login button',
);
must('lib/screens/auth.dart', "labelText: 'أدخل رقم المعرف (رقم الحساب أو 249-رقم الموبايل)',", "labelText: 'أدخل رقم الحساب (6 أرقام) أو رقم الموبايل',", 'auth: login label');

const RESET_SCREEN = `class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _accCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _pw2Ctrl = TextEditingController();
  bool _busy = false;
  String _stage = 'account';
  String _msg = '';

  @override
  void dispose() {
    _accCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    super.dispose();
  }

  String get _account => digitsOnly(_accCtrl.text);

  Future<void> _startFace() async {
    if (_account.length != 6) {
      zSnack(context, 'رقم الحساب لازم 6 أرقام', error: true);
      return;
    }
    final res = await Navigator.of(context).push<FaceVerificationResult>(
      MaterialPageRoute(builder: (_) => const FaceVerificationScreen()),
    );
    if (res == null || !mounted) return;
    final photo = res.photo;
    if (photo == null || photo.isEmpty) {
      zSnack(context, 'ما قدرنا ناخذ الصورة — حاول مرة ثانية', error: true);
      return;
    }
    setState(() { _busy = true; _msg = ''; });
    try {
      final store = StoreScope.read(context);
      final r = await store.requestPasswordReset(accountNumber: _account, facePhoto: photo, faceId: res.faceId, liveness: res.liveness);
      if (!mounted) return;
      if (r['ok'] == true) {
        setState(() { _stage = 'wait'; _msg = 'تم إرسال طلبك — الصورة وصلت للإدارة. أول ما يوافقوا تقدر تحدد كلمة مرور جديدة.'; });
      } else if (r['error'] == 'not_found') {
        zSnack(context, 'رقم الحساب غير موجود', error: true);
      } else if (r['error'] == 'too_many_requests') {
        zSnack(context, 'محاولات كثيرة — انتظر ساعة وحاول مرة ثانية', error: true);
      } else {
        zSnack(context, 'ما قدرنا نرسل الطلب — تأكد من الإنترنت وحاول مرة ثانية', error: true);
      }
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkApproval() async {
    setState(() { _busy = true; _msg = ''; });
    try {
      final r = await BankApi.status(_account);
      if (!mounted) return;
      final st = r['resetStatus'];
      if (r['ok'] != true) {
        setState(() => _msg = 'ما قدرنا نتأكد من الحالة — تأكد من الإنترنت.');
      } else if (st == 'approved') {
        setState(() { _stage = 'newpass'; _msg = 'الإدارة وافقت — اكتب كلمة المرور الجديدة.'; });
      } else if (st == 'rejected') {
        setState(() => _msg = 'الإدارة رفضت الطلب — كلّم الإدارة.');
      } else if (st == 'done') {
        setState(() => _msg = 'كلمة المرور انحددت من قبل — سجّل الدخول.');
      } else {
        setState(() => _msg = 'الطلب لسا ناطر موافقة الإدارة — جرّب بعد شوي.');
      }
    } on StoreException catch (e) {
      if (mounted) setState(() => _msg = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePassword() async {
    final pw = _pwCtrl.text;
    if (pw.length < 4) {
      zSnack(context, 'كلمة المرور الجديدة لازم 4 خانات على الأقل', error: true);
      return;
    }
    if (pw != _pw2Ctrl.text) {
      zSnack(context, 'كلمتان المرور ما متطابقتين', error: true);
      return;
    }
    setState(() { _busy = true; _msg = ''; });
    try {
      final store = StoreScope.read(context);
      await store.applyNewPassword(accountNumber: _account, newPassword: pw);
      if (!mounted) return;
      setState(() { _stage = 'done'; _msg = 'تم — كلمة المرور الجديدة فعّالة. سجّل الدخول الآن.'; });
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لا تستطيع تسجيل الدخول؟')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('استعادة الحساب', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ZColors.greenDark)),
                    const SizedBox(height: 8),
                    const Text(
                      'اكتب رقم حسابك، اعمل تحقق من الوجه، وبنوصل طلبك للإدارة مع صورتك. بعد موافقتهم تحدد كلمة مرور جديدة.',
                      style: TextStyle(fontSize: 13, height: 1.6, color: ZColors.grey),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _accCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      enabled: _stage == 'account',
                      maxLength: 6,
                      decoration: const InputDecoration(labelText: 'رقم الحساب (6 أرقام)', counterText: ''),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_stage == 'account') ...[
                FilledButton.icon(
                  onPressed: _busy ? null : _startFace,
                  icon: const Icon(Icons.face_retouching_natural),
                  label: const Text('تحقق من الوجه وأرسل الطلب'),
                ),
              ],
              if (_stage == 'wait' || _stage == 'newpass') ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _checkApproval,
                  icon: const Icon(Icons.refresh),
                  label: const Text('تحقق من الموافقة'),
                ),
              ],
              if (_stage == 'newpass') ...[
                const SizedBox(height: 14),
                TextField(controller: _pwCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة')),
                const SizedBox(height: 10),
                TextField(controller: _pw2Ctrl, obscureText: true, decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور')),
                const SizedBox(height: 12),
                FilledButton(onPressed: _busy ? null : _savePassword, child: const Text('تعيين كلمة المرور')),
              ],
              if (_msg.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: ZColors.greenSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text(_msg, style: const TextStyle(fontSize: 13, height: 1.6, color: ZColors.greenDark, fontWeight: FontWeight.w700)),
                ),
              ],
              if (_stage == 'done') ...[
                const SizedBox(height: 12),
                FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('رجوع لتسجيل الدخول')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

`;
cut('lib/screens/auth.dart', 'class ResetPasswordScreen extends StatefulWidget {', 'class HelpScreen extends StatelessWidget {', RESET_SCREEN, 'auth: new reset screen');

// help texts: 16 -> 6
let a = read('lib/screens/auth.dart');
const before = (a.match(/16 رقم/g) || []).length;
a = a.replace(/16 رقم/g, '6 أرقام');
fs.writeFileSync('lib/screens/auth.dart', a);
log.push('auth: 16-digit texts replaced: ' + before);

// ---- main.dart: splash ----
must(
  'lib/main.dart',
  `class _RootGateState extends State<RootGate> with WidgetsBindingObserver {\n  Timer? _timer;`,
  `class _RootGateState extends State<RootGate> with WidgetsBindingObserver {\n  Timer? _timer;\n  bool _splashDone = false;`,
  'main: splash flag',
);
must(
  'lib/main.dart',
  `    WidgetsBinding.instance.addObserver(this);\n    _timer = Timer.periodic(const Duration(seconds: 5), (_) {`,
  `    WidgetsBinding.instance.addObserver(this);\n    Timer(const Duration(milliseconds: 2600), () {\n      if (mounted) setState(() => _splashDone = true);\n    });\n    _timer = Timer.periodic(const Duration(seconds: 5), (_) {`,
  'main: splash timer',
);
must(
  'lib/main.dart',
  `    final store = StoreScope.of(context);\n    if (!store.loaded) {`,
  `    final store = StoreScope.of(context);\n    if (!_splashDone) return const ZaidaSplash();\n    if (!store.loaded) {`,
  'main: splash route',
);

const SPLASH = `
class ZaidaSplash extends StatefulWidget {
  const ZaidaSplash({super.key});

  @override
  State<ZaidaSplash> createState() => _ZaidaSplashState();
}

class _ZaidaSplashState extends State<ZaidaSplash> {
  static const _letters = ['z', 'a', 'i', 'd', 'a'];
  int _shown = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 260), (t) {
      if (!mounted) return;
      if (_shown >= _letters.length) {
        t.cancel();
        return;
      }
      setState(() => _shown++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  zLogo(size: 104),
                  const SizedBox(height: 8),
                  const Text('بنك زايدة', style: TextStyle(color: ZColors.greenDark, fontSize: 28, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _letters.length; i++)
                        AnimatedOpacity(
                          opacity: i < _shown ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _letters[i],
                            style: const TextStyle(color: ZColors.gold, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Positioned(bottom: 14, right: 16, child: Text('v1.0.3', style: TextStyle(color: ZColors.grey, fontSize: 11))),
            const Positioned(bottom: 14, left: 0, right: 0, child: Center(child: Text('© 2026 بنك زايدة', style: TextStyle(color: ZColors.grey, fontSize: 11)))),
          ],
        ),
      ),
    );
  }
}
`;
let m = read('lib/main.dart');
if (!m.includes('class ZaidaSplash')) {
  fs.writeFileSync('lib/main.dart', m + SPLASH);
  log.push('main: splash widget');
} else {
  log.push('main: splash widget :: already');
}

// ---- pubspec version ----
must('pubspec.yaml', 'version: 1.0.2+3', 'version: 1.0.3+4', 'pubspec: version 1.0.3+4');

console.log(log.join('\n'));
