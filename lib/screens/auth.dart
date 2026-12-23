import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../face_verify.dart';
import '../main.dart';
import '../store.dart';
import '../submit.dart';
import '../ui.dart';
import 'bank_info.dart';

Widget zLogo({double size = 92}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.22),
    child: Image.asset(
      'assets/icon.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        color: ZColors.greenDark,
        child: Icon(Icons.account_balance, color: ZColors.gold, size: size * 0.5),
      ),
    ),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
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
    _idCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final store = StoreScope.read(context);
    final id = _idCtrl.text.trim();
    final pw = _pwCtrl.text;
    if (id.isEmpty || pw.isEmpty) {
      zSnack(context, 'اكتب رقم الحساب وكلمة المرور', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('zaida_last_account', id);
      } catch (_) {}
      final acc = store.verifyCredentials(id, pw);
      await store.syncAccount(acc.number);
      if (!mounted) return;
      await _routeByStatus(acc);
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _routeByStatus(BankAccount acc) async {
    final store = StoreScope.read(context);
    switch (acc.status) {
      case 'approved':
        await store.loginAccount(acc.number);
        break;
      case 'pending':
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PendingScreen(accountNumber: acc.number)));
        break;
      case 'rejected':
        if (mounted) zSnack(context, 'تم رفض طلب فتح الحساب', error: true);
        break;
      case 'banned':
        if (mounted) zSnack(context, 'تم حظر الحساب — تواصل مع الإدارة', error: true);
        break;
      default:
        if (mounted) zSnack(context, 'حالة الحساب غير معروفة', error: true);
    }
  }

  Future<void> _shareDialog() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('بنك زايدة'),
        content: const Text('شارك التطبيق مع أصحابك — بنك زايدة، الخدمات المالية الرقمية من زايدة.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
      ),
    );
  }

  void _infoDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
      ),
    );
  }

  static const String kZaidaSite = 'https://zaida.bdalwdwdsalh8.workers.dev';
  static const String kZaidaFacebook = 'https://www.facebook.com/1596167180239159';

  Future<void> _openUrl(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) zSnack(context, 'ما قدرنا نفتح الرابط — تأكد إن في متصفح', error: true);
    } catch (_) {
      if (mounted) zSnack(context, 'ما قدرنا نفتح الرابط — تأكد إن في متصفح', error: true);
    }
  }

  void _openSite() => _openUrl(kZaidaSite);

  void _openFacebook() => _openUrl(kZaidaFacebook);

  void _openBankInfo() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BankInfoScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final expired = store.sessionExpiredNotice;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [ZColors.greenDark, ZColors.green, Color(0xFF0A2F24)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.qr_code_2, color: Colors.white70),
                            onPressed: _shareDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      zLogo(size: 96),
                      const SizedBox(height: 10),
                      const Text(
                        'بنك زايدة',
                        style: TextStyle(color: Colors.white, fontSize: 33.5, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'حوّل، استلم، وادفع من محفظتك بسهولة وأمان',
                        style: TextStyle(color: ZColors.goldSoft.withValues(alpha: 0.9), fontSize: 13.5),
                      ),
                      const SizedBox(height: 18),
                      if (expired)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: ZColors.gold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: ZColors.gold.withValues(alpha: 0.6)),
                          ),
                          child: const Text(
                            'انتهت الجلسة — سجّل الدخول مرة ثانية',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: ZColors.goldSoft, fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      TextField(
                        controller: _idCtrl,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.text,
                        decoration: const InputDecoration(
                          hintText: 'أدخل رقم الحساب (6 أرقام) أو رقم الموبايل',
                          prefixIcon: Icon(Icons.person_outline, color: ZColors.green),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pwCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          hintText: 'أدخل كلمة المرور',
                          prefixIcon: const Icon(Icons.lock_outline, color: ZColors.green),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: ZColors.grey),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _busy ? null : _login,
                          child: _busy
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('تسجيل الدخول'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
                            child: const Text('تسجيل جديد؟', style: TextStyle(color: ZColors.goldSoft)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResetPasswordScreen())),
                            child: const Text('لا تستطيع تسجيل الدخول؟', style: TextStyle(color: ZColors.goldSoft)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.18),
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
                ),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _bottomItem(Icons.account_balance, 'بنك زايدة', _openBankInfo),
                    _bottomItem(Icons.public, 'موقعنا', _openSite),
                    _bottomItem(Icons.help_outline, 'المساعدة', _openSite),
                    _bottomItem(Icons.facebook, 'فيسبوك', _openFacebook),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 20),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _pwCtrl = TextEditingController();
  final _pw2Ctrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _ccCtrl = TextEditingController(text: '+249');
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _idNumberCtrl = TextEditingController();
  String _gender = kGenders.first;
  String _idType = kIdTypes.first;
  Uint8List? _idPhotoBytes;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    _nameCtrl.dispose();
    _ccCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _idNumberCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 10, 12, 31),
    );
    if (picked == null) return;
    setState(() => _dobCtrl.text = '${picked.year}-${two(picked.month)}-${two(picked.day)}');
  }

  Future<void> _chooseIdPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('من المعرض'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('بالكاميرا'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 70);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _idPhotoBytes = bytes);
    } catch (_) {
      if (mounted) zSnack(context, 'تعذر فتح الصور', error: true);
    }
  }

  Future<void> _submit() async {
    final store = StoreScope.read(context);
    if (_pwCtrl.text.length < 4) {
      zSnack(context, 'كلمة المرور لازم 4 خانات على الأقل', error: true);
      return;
    }
    if (_pwCtrl.text != _pw2Ctrl.text) {
      zSnack(context, 'تأكيد كلمة المرور ما يطابق', error: true);
      return;
    }
    if (_nameCtrl.text.trim().length < 2) {
      zSnack(context, 'اكتب الاسم الكامل', error: true);
      return;
    }
    final phone = normalizePhone(_ccCtrl.text, _phoneCtrl.text);
    if (phone.length < 11) {
      zSnack(context, 'رقم الموبايل غير صحيح', error: true);
      return;
    }
    if (!_emailCtrl.text.contains('@') || !_emailCtrl.text.contains('.')) {
      zSnack(context, 'اكتب إيميل صحيح', error: true);
      return;
    }
    if (_dobCtrl.text.trim().isEmpty) {
      zSnack(context, 'اكتب تاريخ الميلاد', error: true);
      return;
    }
    if (_idPhotoBytes == null || _idPhotoBytes!.isEmpty) {
      zSnack(context, 'ارفع صورة المستند', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final face = await Navigator.of(context).push<FaceVerificationResult>(
        MaterialPageRoute(builder: (_) => const FaceVerificationScreen()),
      );
      if (!mounted) return;
      if (face == null) {
        zSnack(context, 'لازم التحقق من الوجه لإكمال التسجيل', error: true);
        return;
      }
      final dir = await getApplicationDocumentsDirectory();
      final idsDir = Directory('${dir.path}/zaida_ids');
      if (!await idsDir.exists()) await idsDir.create(recursive: true);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final idPath = '${idsDir.path}/id_$ts.jpg';
      await File(idPath).writeAsBytes(_idPhotoBytes!);
      final facePath = '${idsDir.path}/face_$ts.jpg';
      final facePhoto = face.photo;
      if (facePhoto != null && facePhoto.contains(',')) {
        final raw = base64Decode(facePhoto.split(',').last);
        await File(facePath).writeAsBytes(raw);
      }
      final acc = await store.register(
        name: _nameCtrl.text,
        phone: phone,
        password: _pwCtrl.text,
        email: _emailCtrl.text,
        dob: _dobCtrl.text,
        gender: _gender,
        idType: _idType,
        idNumber: _idNumberCtrl.text,
        idPhotoPath: idPath,
        facePhotoPath: facePath,
        faceEnrolled: true,
        faceId: face.faceId,
        liveness: face.liveness,
      );
      await FaceStore.save(acc.number, face);
      await submitRegistration(store, acc);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PendingScreen(accountNumber: acc.number, justCreated: true)));
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) zSnack(context, 'تعذر إكمال التسجيل — حاول مرة تانية', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل حساب جديد')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: zLogo(size: 64)),
              const SizedBox(height: 8),
              const Text(
                'بنك زايدة',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: ZColors.greenDark),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _pwCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'كلمة المرور',
                  prefixIcon: const Icon(Icons.lock_outline, color: ZColors.green),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: ZColors.grey),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw2Ctrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'تأكيد كلمة المرور',
                  prefixIcon: Icon(Icons.lock_outline, color: ZColors.green),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'الاسم الكامل',
                  prefixIcon: Icon(Icons.person_outline, color: ZColors.green),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _ccCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'رمز الدولة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'رقم الموبايل (مثال 912345678)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'الإيميل',
                  prefixIcon: Icon(Icons.email_outlined, color: ZColors.green),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dobCtrl,
                readOnly: true,
                onTap: _pickDate,
                decoration: const InputDecoration(
                  labelText: 'تاريخ الميلاد',
                  hintText: 'اضغط لاختيار التاريخ',
                  prefixIcon: Icon(Icons.cake_outlined, color: ZColors.green),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('الجنس:', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  for (final g in kGenders)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(g),
                        selected: _gender == g,
                        onSelected: (_) => setState(() => _gender = g),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _idType,
                decoration: const InputDecoration(
                  labelText: 'نوع المستند',
                  prefixIcon: Icon(Icons.badge_outlined, color: ZColors.green),
                ),
                items: kIdTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _idType = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _idNumberCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'رقم المستند (اختياري)',
                  prefixIcon: Icon(Icons.numbers, color: ZColors.green),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _busy ? null : _chooseIdPhoto,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 130,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ZColors.green.withValues(alpha: 0.4)),
                  ),
                  child: _idPhotoBytes == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined, color: ZColors.green, size: 34),
                            SizedBox(height: 6),
                            Text('ارفع صورة المستند', style: TextStyle(fontWeight: FontWeight.w700)),
                            Text('جواز / رقم وطني / رخصة قيادة / رقم قومي', style: TextStyle(color: ZColors.grey, fontSize: 13.5)),
                          ],
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(_idPhotoBytes!, fit: BoxFit.cover, width: double.infinity),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _submit,
                  icon: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.face_retouching_natural),
                  label: const Text('إنشاء الحساب والتحقق من الوجه'),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'بعد التسجيل راح يوصلك تأكيد من المشرف لفتح الحساب — ما تقدر تسجّل الدخول قبل موافقته.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ZColors.grey, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key, required this.accountNumber, this.justCreated = false});

  final String accountNumber;
  final bool justCreated;

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  Timer? _timer;
  bool _checking = false;
  String _status = 'pending';
  String? _note;

  @override
  void initState() {
    super.initState();
    final store = StoreScope.read(context);
    final acc = store.accounts[widget.accountNumber];
    _status = acc?.status ?? 'pending';
    if (widget.justCreated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showCreatedDialog());
    }
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh(silent: true));
  }

  Future<void> _showCreatedDialog() async {
    if (!mounted) return;
    final number = widget.accountNumber;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('تم إنشاء حسابك!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('رقم حسابك البنكي:', style: TextStyle(color: ZColors.grey)),
            const SizedBox(height: 8),
            SelectableText(
              number,
              style: const TextStyle(fontSize: 24.5, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: ZColors.greenDark),
            ),
            const SizedBox(height: 10),
            const Text(
              'احفظ هذا الرقم — بتستخدمه مع كلمة المرور لتسجيل الدخول بعد ما يوافق المشرف على فتح الحساب. راح يوصلك تأكيد أول ما يتم الموافقة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: number));
              zSnack(context, 'تم نسخ رقم الحساب');
            },
            child: const Text('نسخ الرقم'),
          ),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تم، حفظته')),
        ],
      ),
    );
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_checking) return;
    _checking = true;
    final store = StoreScope.read(context);
    final st = await store.refreshStatus(widget.accountNumber);
    _checking = false;
    if (!mounted) return;
    setState(() {
      _status = st;
      if (!silent) _note = null;
    });
    if (st == 'approved' || st == 'rejected' || st == 'banned') {
      _timer?.cancel();
    }
  }

  Future<void> _resend() async {
    final store = StoreScope.read(context);
    final acc = store.accounts[widget.accountNumber];
    if (acc == null) return;
    setState(() => _note = 'جاري إعادة الإرسال...');
    final ok = await submitRegistration(store, acc);
    if (!mounted) return;
    setState(() => _note = ok ? 'تم إرسال طلبك للمشرف ✅' : 'تعذّر الإرسال — تأكد من الإنترنت وحاول مرة تانية');
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.accounts[widget.accountNumber];
    final approved = _status == 'approved';
    final rejected = _status == 'rejected';
    final banned = _status == 'banned';
    final sent = acc?.botSent ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('حالة الحساب')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZPanel(
                child: Column(
                  children: [
                    const Icon(Icons.account_balance, color: ZColors.green, size: 40),
                    const SizedBox(height: 6),
                    const Text('رقم حسابك البنكي', style: TextStyle(color: ZColors.grey)),
                    const SizedBox(height: 6),
                    SelectableText(
                      widget.accountNumber,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24.5, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: ZColors.greenDark),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: widget.accountNumber));
                        zSnack(context, 'تم نسخ رقم الحساب');
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('نسخ الرقم'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ZPanel(
                child: Column(
                  children: [
                    if (approved) ...[
                      const Icon(Icons.verified, color: ZColors.green, size: 46),
                      const SizedBox(height: 6),
                      const Text('تمت الموافقة على فتح حسابك ✅', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ZColors.greenDark)),
                      const SizedBox(height: 6),
                      const Text('تقدر الآن تسجّل الدخول برقم حسابك وكلمة المرور.', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey)),
                    ] else if (rejected || banned) ...[
                      const Icon(Icons.block, color: ZColors.red, size: 46),
                      const SizedBox(height: 6),
                      Text(
                        rejected ? 'تم رفض طلب فتح الحساب' : 'تم حظر الحساب — تواصل مع الإدارة',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ZColors.red),
                      ),
                    ] else ...[
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3)),
                      const SizedBox(height: 10),
                      const Text('حسابك ناطر موافقة المشرف', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ZColors.greenDark)),
                      const SizedBox(height: 6),
                      const Text(
                        'راح يوصلك تأكيد لفتح حسابك أول ما يوافق. الصفحة تتحقق لحالها كل 8 ثواني.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ZColors.grey, fontSize: 14.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sent ? 'تم إرسال طلبك وبياناتك للمشرف ✅' : 'لسا ما انرسل طلبك للمشرف',
                        style: TextStyle(color: sent ? ZColors.green : ZColors.red, fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                    if (_note != null) ...[
                      const SizedBox(height: 8),
                      Text(_note!, textAlign: TextAlign.center, style: const TextStyle(color: ZColors.greenDark, fontWeight: FontWeight.w700, fontSize: 14.5)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (!approved && !rejected && !banned) ...[
                FilledButton.icon(onPressed: () => _refresh(), icon: const Icon(Icons.refresh), label: const Text('تحديث الحالة')),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _resend, icon: const Icon(Icons.send), label: const Text('إعادة إرسال الطلب للمشرف')),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: Text(approved ? 'تسجيل الدخول' : 'رجوع لتسجيل الدخول'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ResetPasswordScreen extends StatefulWidget {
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
                    const Text('استعادة الحساب', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: ZColors.greenDark)),
                    const SizedBox(height: 8),
                    const Text(
                      'اكتب رقم حسابك، اعمل تحقق من الوجه، وبنوصل طلبك للإدارة مع صورتك. بعد موافقتهم تحدد كلمة مرور جديدة.',
                      style: TextStyle(fontSize: 14.5, height: 1.6, color: ZColors.grey),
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
                  child: Text(_msg, style: const TextStyle(fontSize: 14.5, height: 1.6, color: ZColors.greenDark, fontWeight: FontWeight.w700)),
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

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      ['كيف أسجّل حساب جديد؟', 'من شاشة الدخول اضغط «تسجيل جديد؟»، اكتب كلمة المرور وتأكيدها ثم بياناتك، ارفع صورة المستند، وبعدها التحقق من الوجه. يعطيك التطبيق رقم حساب (6 أرقام) — احفظه.'],
      ['متى أقدر أدخل حسابي؟', 'بعد ما يوافق المشرف على فتح الحساب من البوت. من شاشة «حالة الحساب» تقدر تحدّث الحالة.'],
      ['كيف أدخل؟', 'برقم الحساب (6 أرقام) وكلمة المرور، أو بزر «تسجيل الدخول بالوجه».'],
      ['ليش تنتهي الجلسة؟', 'لأمانك: الجلسة تنتهي بعد 10 دقائق وتحتاج تسجّل الدخول مرة ثانية، وأيضاً لما تسكّر التطبيق.'],
      ['هل هذا بنك حقيقي؟', 'بنك زايدة خدمة مالية رقمية من زايدة. حسابك بيحتاج موافقة المشرف قبل الاستخدام، وبياناتك وأرصدتك محفوظة في حسابك.'],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('المساعدة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            for (final it in items)
              ZPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(it[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ZColors.greenDark)),
                    const SizedBox(height: 6),
                    Text(it[1], style: const TextStyle(height: 1.6, fontSize: 14.5)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
