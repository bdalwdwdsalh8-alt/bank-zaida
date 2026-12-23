import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../face_verify.dart';
import '../main.dart';
import '../store.dart';
import '../ui.dart';
import 'common.dart';

// ---------------------------------------------------------------------------
// Transfers
// ---------------------------------------------------------------------------

class TransfersScreen extends StatelessWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('تحويلات')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _menuTile(context, Icons.account_balance, 'تحويل لحسابات بنك زايدة', 'برقم الحساب (16 رقم)', () => push(const BankTransferScreen(otherBank: false))),
          _menuTile(context, Icons.phone_android, 'الدفع عبر الموبايل', 'إرسال مبلغ لرقم موبايل', () => push(const MobilePaymentScreen())),
          _menuTile(context, Icons.credit_card, 'تحويل لبنك آخر (باستخدام رقم البطاقة)', 'برقم البطاقة / الحساب (16 رقم)', () => push(const BankTransferScreen(otherBank: true))),
          _menuTile(context, Icons.people_alt_outlined, 'إدارة المستفيدين', 'إضافة وحذف المستفيدين', () => push(const BeneficiariesScreen())),
        ],
      ),
    );
  }
}

Widget _menuTile(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ZPanel(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(color: ZColors.greenSoft, shape: BoxShape.circle),
          child: Icon(icon, color: ZColors.green, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: ZColors.grey, fontSize: 12)),
        trailing: const Icon(Icons.chevron_left, color: ZColors.green),
        onTap: onTap,
      ),
    ),
  );
}

class BankTransferScreen extends StatefulWidget {
  const BankTransferScreen({super.key, required this.otherBank});

  final bool otherBank;

  @override
  State<BankTransferScreen> createState() => _BankTransferScreenState();
}

class _BankTransferScreenState extends State<BankTransferScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _accCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _accCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final store = StoreScope.read(context);
    final to = digitsOnly(_accCtrl.text);
    final amount = parseAmount(_amountCtrl.text);
    if (to.length != 16) {
      zSnack(context, 'أدخل رقم الحساب/الرقم المرجعي (16 رقم)', error: true);
      return;
    }
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    if (!widget.otherBank) {
      final target = store.accounts[to];
      if (target == null) {
        zSnack(context, 'رقم الحساب غير موجود في بنك زايدة', error: true);
        return;
      }
      final ok = await confirmSheet(context, 'تأكيد التحويل', [
        const MapEntry('إلى', ''),
        MapEntry('المستفيد', target.name),
        MapEntry('رقم الحساب', to),
        MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      ]);
      if (!ok || !mounted) return;
      setState(() => _busy = true);
      await runSafe(context, () async {
        final tx = await store.transferToZaida(toNumber: to, amount: amount, note: _noteCtrl.text);
        if (!mounted) return;
        await showReceipt(context, title: 'تم التحويل', rows: [
          MapEntry('المستفيد', target.name),
          MapEntry('رقم الحساب', to),
          MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
        ], reference: tx.reference);
        if (mounted) Navigator.of(context).pop();
      });
      if (mounted) setState(() => _busy = false);
    } else {
      final ok = await confirmSheet(context, 'تأكيد التحويل', [
        MapEntry('إلى بنك آخر', '••••${to.substring(12)}'),
        MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      ]);
      if (!ok || !mounted) return;
      setState(() => _busy = true);
      await runSafe(context, () async {
        final tx = await store.transferOtherBank(cardNumber: to, amount: amount);
        if (!mounted) return;
        await showReceipt(context, title: 'تم التحويل', rows: [
          MapEntry('إلى بنك آخر', '••••${to.substring(12)}'),
          MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
        ], reference: tx.reference);
        if (mounted) Navigator.of(context).pop();
      });
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final beneficiaries = store.myBeneficiaries();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.otherBank ? 'تحويل لبنك آخر' : 'تحويل لحسابات بنك زايدة'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: ZColors.gold,
          tabs: const [Tab(text: 'دفع مباشر'), Tab(text: 'المستفيدين')],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _accCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'أدخل رقم الحساب/الرقم المرجعي (16 رقم)',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'المبلغ (ج.س)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _busy ? null : _send,
                  child: const Text('إرسال'),
                ),
              ],
            ),
          ),
          beneficiaries.isEmpty
              ? const ZEmpty(text: 'لا يوجد مستفيدين', icon: Icons.people_outline)
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: beneficiaries.length,
                  itemBuilder: (c, i) {
                    final b = beneficiaries[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ZPanel(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('${b.bank} · ${b.accountNumber}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12)),
                          trailing: FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(70, 36)),
                            onPressed: () {
                              _accCtrl.text = b.accountNumber;
                              _tabs.animateTo(0);
                            },
                            child: const Text('تحويل'),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}

class MobilePaymentScreen extends StatefulWidget {
  const MobilePaymentScreen({super.key});

  @override
  State<MobilePaymentScreen> createState() => _MobilePaymentScreenState();
}

class _MobilePaymentScreenState extends State<MobilePaymentScreen> {
  final _phoneCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final store = StoreScope.read(context);
    final phone = normalizePhone('249', _phoneCtrl.text);
    final amount = parseAmount(_amountCtrl.text);
    if (phone.length < 11) {
      zSnack(context, 'اكتب رقم موبايل صحيح', error: true);
      return;
    }
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    final ok = await confirmSheet(context, 'تأكيد الدفع عبر الموبايل', [
      MapEntry('رقم الموبايل', phone),
      MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
    ]);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runSafe(context, () async {
      final tx = await store.mobilePayment(phone: phone, amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم الدفع', rows: [
        MapEntry('رقم الموبايل', phone),
        MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      ], reference: tx.reference);
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الدفع عبر الموبايل')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _phoneCtrl,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الموبايل (مثال 912345678)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'المبلغ (ج.س)'),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: _busy ? null : _pay, child: const Text('دفع')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bills
// ---------------------------------------------------------------------------

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final bills = store.myBills();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('دفع فواتير'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: ZColors.gold,
            tabs: [Tab(text: 'فواتير'), Tab(text: 'دفع مباشر'), Tab(text: 'السجل')],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(14),
              children: [
                _menuTile(context, Icons.bolt, 'شراء الكهرباء', 'سوداني للكهرباء / هيئة كهرباء الخرطوم', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillPayScreen(category: 'شراء الكهرباء')))),
                _menuTile(context, Icons.school_outlined, 'التعليم', 'رسوم جامعة / مدرسة', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillPayScreen(category: 'التعليم')))),
                _menuTile(context, Icons.account_balance_outlined, 'خدمات حكومية', 'جوازات / ضرائب', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillPayScreen(category: 'خدمات حكومية')))),
              ],
            ),
            const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: _DirectPayForm(),
            ),
            bills.isEmpty
                ? const ZEmpty(text: 'لا يوجد سجلات', icon: Icons.receipt_long_outlined)
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: bills.length,
                    itemBuilder: (c, i) {
                      final b = bills[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ZPanel(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${b.category} — ${b.provider}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                    Text('${b.reference} · ${fmtDate(b.date)}', style: const TextStyle(color: ZColors.grey, fontSize: 11)),
                                  ],
                                ),
                              ),
                              Text('${fmtMoney(b.amount)} ج.س', style: const TextStyle(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }
}

class _DirectPayForm extends StatefulWidget {
  const _DirectPayForm();

  @override
  State<_DirectPayForm> createState() => _DirectPayFormState();
}

class _DirectPayFormState extends State<_DirectPayForm> {
  final _providerCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _providerCtrl.dispose();
    _refCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final store = StoreScope.read(context);
    final provider = _providerCtrl.text.trim();
    final ref = _refCtrl.text.trim();
    final amount = parseAmount(_amountCtrl.text);
    if (provider.isEmpty || ref.isEmpty || amount <= 0) {
      zSnack(context, 'املأ كل الخانات', error: true);
      return;
    }
    final ok = await confirmSheet(context, 'تأكيد الدفع المباشر', [
      MapEntry('الجهة', provider),
      MapEntry('الرقم المرجعي', ref),
      MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
    ]);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runSafe(context, () async {
      final tx = await store.payBill(category: 'دفع مباشر', provider: provider, reference: ref, amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم الدفع', rows: [
        MapEntry('الجهة', provider),
        MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      ], reference: tx.reference);
      _providerCtrl.clear();
      _refCtrl.clear();
      _amountCtrl.clear();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(controller: _providerCtrl, decoration: const InputDecoration(labelText: 'اسم الجهة / المفوتر')),
        const SizedBox(height: 12),
        TextField(controller: _refCtrl, decoration: const InputDecoration(labelText: 'الرقم المرجعي')),
        const SizedBox(height: 12),
        TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
        const SizedBox(height: 18),
        FilledButton(onPressed: _busy ? null : _pay, child: const Text('دفع مباشر')),
      ],
    );
  }
}

class BillPayScreen extends StatefulWidget {
  const BillPayScreen({super.key, required this.category});

  final String category;

  @override
  State<BillPayScreen> createState() => _BillPayScreenState();
}

class _BillPayScreenState extends State<BillPayScreen> {
  final _refCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  late String _provider;
  bool _busy = false;

  List<String> get _providers {
    switch (widget.category) {
      case 'شراء الكهرباء':
        return ['شركة سوداني للكهرباء', 'هيئة كهرباء ولاية الخرطوم'];
      case 'التعليم':
        return ['رسوم جامعة', 'رسوم مدرسة'];
      case 'خدمات حكومية':
        return ['رسوم جوازات', 'ضرائب'];
      default:
        return ['مفوتر'];
    }
  }

  @override
  void initState() {
    super.initState();
    _provider = _providers.first;
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final store = StoreScope.read(context);
    final ref = _refCtrl.text.trim();
    final amount = parseAmount(_amountCtrl.text);
    if (ref.isEmpty || amount <= 0) {
      zSnack(context, 'املأ الرقم المرجعي والمبلغ', error: true);
      return;
    }
    final ok = await confirmSheet(context, 'تأكيد الدفع', [
      MapEntry('الفئة', widget.category),
      MapEntry('الجهة', _provider),
      MapEntry('الرقم المرجعي', ref),
      MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
    ]);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runSafe(context, () async {
      final tx = await store.payBill(category: widget.category, provider: _provider, reference: ref, amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم الدفع', rows: [
        MapEntry('الجهة', _provider),
        MapEntry('الرقم المرجعي', ref),
        MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      ], reference: tx.reference);
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.category)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: _provider,
              decoration: const InputDecoration(labelText: 'الجهة'),
              items: _providers.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _provider = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(controller: _refCtrl, decoration: const InputDecoration(labelText: 'رقم العداد / الرقم المرجعي')),
            const SizedBox(height: 12),
            TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
            const SizedBox(height: 18),
            FilledButton(onPressed: _busy ? null : _pay, child: const Text('دفع')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Account details
// ---------------------------------------------------------------------------

class AccountDetailsScreen extends StatelessWidget {
  const AccountDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final acc = StoreScope.of(context).account;
    if (acc == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الحساب')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          ZPanel(
            child: Column(
              children: [
                _row('الاسم', acc.name),
                _row('رقم الحساب', acc.number),
                _row('الرصيد', '${fmtMoney(acc.balance)} ج.س'),
                _row('الحالة', acc.status == 'approved' ? 'مفعل' : acc.status),
                _row('الإيقاف', acc.frozen ? 'موقوف' : 'غير موقوف'),
                _row('الموبايل', acc.phone),
                _row('الإيميل', acc.email),
                _row('تاريخ الميلاد', acc.dob),
                _row('الجنس', acc.gender),
                _row('المستند', acc.idType),
                _row('تاريخ الفتح', fmtDate(acc.createdAt)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text('نسخة تجريبية — لا تتم أي عمليات مصرفية حقيقية', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(color: ZColors.grey, fontSize: 13)),
          const SizedBox(width: 12),
          Expanded(child: Text(v, textAlign: TextAlign.left, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cardless withdraw
// ---------------------------------------------------------------------------

class CardlessWithdrawScreen extends StatefulWidget {
  const CardlessWithdrawScreen({super.key});

  @override
  State<CardlessWithdrawScreen> createState() => _CardlessWithdrawScreenState();
}

class _CardlessWithdrawScreenState extends State<CardlessWithdrawScreen> {
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _issue() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    setState(() => _busy = true);
    await runSafe(context, () async {
      final code = await store.cardlessWithdraw(amount);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('رمز السحب بدون بطاقة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(code, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 6, color: ZColors.greenDark)),
              const SizedBox(height: 8),
              Text('المبلغ: ${fmtMoney(amount)} ج.س', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('صالح 30 دقيقة — اطلبه من أي صراف آلي (تجريبي)', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey, fontSize: 12)),
            ],
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تم'))],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سحب بدون بطاقة')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('أصدر رمز سحب من التطبيق واستلم مبلغك من الصراف الآلي بدون بطاقة.', style: TextStyle(color: ZColors.grey, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
            const SizedBox(height: 18),
            FilledButton(onPressed: _busy ? null : _issue, child: const Text('إصدار رمز السحب')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Zaida PAY (QR)
// ---------------------------------------------------------------------------

class PayQrScreen extends StatelessWidget {
  const PayQrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final acc = StoreScope.of(context).account;
    if (acc == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(title: const Text('بنك زايدة PAY')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            ZPanel(
              child: Column(
                children: [
                  const Text('امسح الرمز للدفع لحسابك', style: TextStyle(color: ZColors.grey)),
                  const SizedBox(height: 12),
                  QrImageView(
                    data: 'ZAIDA-PAY:${acc.number}',
                    version: QrVersions.auto,
                    size: 210,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 10),
                  Text(acc.number, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                  Text(acc.name, style: const TextStyle(color: ZColors.grey, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ZPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('ادفع برمز متجر', style: TextStyle(fontWeight: FontWeight.w800, color: ZColors.greenDark)),
                  const SizedBox(height: 10),
                  TextField(controller: TextEditingController(), enabled: false, decoration: const InputDecoration(labelText: 'قريباً — استخدم التحويلات حالياً'), visible: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Deposits
// ---------------------------------------------------------------------------

class DepositsScreen extends StatefulWidget {
  const DepositsScreen({super.key});

  @override
  State<DepositsScreen> createState() => _DepositsScreenState();
}

class _DepositsScreenState extends State<DepositsScreen> {
  final _amountCtrl = TextEditingController();
  int _months = 3;
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  double get _rate => _months == 3 ? 12.0 : (_months == 6 ? 15.0 : 18.0);

  Future<void> _openDeposit() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    final ok = await confirmSheet(context, 'فتح وديعة استثمارية', [
      MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
      MapEntry('المدة', '$_months شهر'),
      MapEntry('نسبة الربح', '$_rate% سنوياً'),
    ]);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runSafe(context, () async {
      final d = await store.createDeposit(amount: amount, months: _months);
      if (!mounted) return;
      await showReceipt(context, title: 'تم فتح الوديعة', rows: [
        MapEntry('المبلغ', '${fmtMoney(d.amount)} ج.س'),
        MapEntry('المدة', '${d.months} شهر'),
        MapEntry('نسبة الربح', '${d.rate}% سنوياً'),
        MapEntry('تاريخ الاستحقاق', fmtDate(d.maturity)),
      ]);
      _amountCtrl.clear();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final deposits = store.myDeposits();
    return Scaffold(
      appBar: AppBar(title: const Text('طلب الودائع الاستثمارية')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('فتح وديعة جديدة', style: TextStyle(fontWeight: FontWeight.w800, color: ZColors.greenDark)),
                const SizedBox(height: 10),
                TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in [3, 6, 12])
                      ChoiceChip(
                        label: Text('$m شهر'),
                        selected: _months == m,
                        onSelected: (_) => setState(() => _months = m),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('نسبة الربح: $_rate% سنوياً', style: const TextStyle(color: ZColors.grey, fontSize: 12)),
                const SizedBox(height: 12),
                FilledButton(onPressed: _busy ? null : _openDeposit, child: const Text('فتح الوديعة')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (deposits.isEmpty)
            const ZEmpty(text: 'لا يوجد ودائع', icon: Icons.savings_outlined)
          else
            for (final d in deposits)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ZPanel(
                  child: Row(
                    children: [
                      const Icon(Icons.savings, color: ZColors.green),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${fmtMoney(d.amount)} ج.س — ${d.months} شهر', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            Text('${d.rate}% · استحقاق ${fmtDate(d.maturity)}', style: const TextStyle(color: ZColors.grey, fontSize: 11)),
                          ],
                        ),
                      ),
                      Text(d.status, style: const TextStyle(color: ZColors.green, fontSize: 12)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Beneficiaries
// ---------------------------------------------------------------------------

class BeneficiariesScreen extends StatelessWidget {
  const BeneficiariesScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    String bank = 'بنك زايدة';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('مستفيد جديد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم')),
              const SizedBox(height: 10),
              TextField(controller: accCtrl, textDirection: TextDirection.ltr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم الحساب')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: bank,
                items: const [DropdownMenuItem(value: 'بنك زايدة', child: Text('بنك زايدة')), DropdownMenuItem(value: 'بنك آخر', child: Text('بنك آخر'))],
                onChanged: (v) {
                  if (v != null) setS(() => bank = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok == true) {
      if (!context.mounted) return;
      final store = StoreScope.read(context);
      await runSafe(context, () async {
        await store.addBeneficiary(name: nameCtrl.text, accountNumber: digitsOnly(accCtrl.text), bank: bank);
        if (context.mounted) zSnack(context, 'تمت الإضافة');
      });
    }
    nameCtrl.dispose();
    accCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final list = store.myBeneficiaries();
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة المستفيدين')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        backgroundColor: ZColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('مستفيد جديد'),
      ),
      body: list.isEmpty
          ? const ZEmpty(text: 'لا يوجد مستفيدين — أضف مستفيداً جديداً', icon: Icons.people_outline)
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              itemBuilder: (c, i) {
                final b = list[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ZPanel(
                    child: Row(
                      children: [
                        const CircleAvatar(backgroundColor: ZColors.greenSoft, child: Icon(Icons.person, color: ZColors.green)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${b.bank} · ${b.accountNumber}', textDirection: TextDirection.ltr, style: const TextStyle(color: ZColors.grey, fontSize: 12)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: ZColors.red),
                          onPressed: () => runSafe(context, () => store.removeBeneficiary(b.id)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Transactions
// ---------------------------------------------------------------------------

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final list = StoreScope.of(context).myTxns();
    return Scaffold(
      appBar: AppBar(title: const Text('المعاملات السابقة')),
      body: list.isEmpty
          ? const ZEmpty(text: 'لا يوجد معاملات', icon: Icons.history)
          : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (c, i) {
                final t = list[i];
                final pos = t.amount >= 0;
                return ZPanel(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: pos ? ZColors.greenSoft : const Color(0xFFFFE9E9),
                        child: Icon(pos ? Icons.arrow_downward : Icons.arrow_upward, color: pos ? ZColors.green : ZColors.red, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            Text('${fmtDate(t.date)} · ${t.reference}', style: const TextStyle(color: ZColors.grey, fontSize: 11)),
                          ],
                        ),
                      ),
                      Text('${pos ? '+' : ''}${fmtMoney(t.amount)}', style: TextStyle(fontWeight: FontWeight.w800, color: pos ? ZColors.green : ZColors.red)),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cards
// ---------------------------------------------------------------------------

class CardsScreen extends StatelessWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cards = store.myCards();
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة البطاقات')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final c in cards)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  Container(
                    height: 150,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: c.frozen ? [const Color(0xFF5A6B63), const Color(0xFF7B8C84)] : [ZColors.greenDark, ZColors.greenMid],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_balance, color: ZColors.gold, size: 20),
                            const SizedBox(width: 6),
                            const Text('بنك زايدة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                            const Spacer(),
                            if (c.frozen) const Text('مجمدة', style: TextStyle(color: ZColors.goldSoft, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const Spacer(),
                        Text('••••  ••••  ••••  ${c.last4}', style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(c.label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            const Spacer(),
                            Text(c.expiry, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => runSafe(context, () => store.toggleCard(c.id)),
                          icon: Icon(c.frozen ? Icons.lock_open : Icons.lock_outline, size: 18),
                          label: Text(c.frozen ? 'تفعيل البطاقة' : 'تجميد البطاقة'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => runSafe(context, () async {
              await store.addCard();
              if (context.mounted) zSnack(context, 'تم إصدار بطاقة جديدة');
            }),
            icon: const Icon(Icons.add_card),
            label: const Text('إصدار بطاقة جديدة'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Requests
// ---------------------------------------------------------------------------

class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('طلب جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'نوع الطلب (مثال: شهادة رصيد)')),
            const SizedBox(height: 10),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final store = StoreScope.read(context);
      await runSafe(context, () async {
        await store.addRequest(title: titleCtrl.text, note: noteCtrl.text);
        if (context.mounted) zSnack(context, 'تم إرسال الطلب');
      });
    }
    titleCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = StoreScope.of(context).myRequests();
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        backgroundColor: ZColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('طلب جديد'),
      ),
      body: list.isEmpty
          ? const ZEmpty(text: 'لا يوجد طلبات', icon: Icons.assignment_outlined)
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              itemBuilder: (c, i) {
                final r = list[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ZPanel(
                    child: Row(
                      children: [
                        const Icon(Icons.assignment_outlined, color: ZColors.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                              if (r.note.isNotEmpty) Text(r.note, style: const TextStyle(color: ZColors.grey, fontSize: 12)),
                              Text(fmtDate(r.date), style: const TextStyle(color: ZColors.grey, fontSize: 11)),
                            ],
                          ),
                        ),
                        Text(r.status, style: const TextStyle(color: ZColors.green, fontSize: 12, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Standing orders
// ---------------------------------------------------------------------------

class StandingOrdersScreen extends StatelessWidget {
  const StandingOrdersScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final toCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final dayCtrl = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('أمر دفع دائم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'الاسم / الوصف')),
              const SizedBox(height: 10),
              TextField(controller: toCtrl, textDirection: TextDirection.ltr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم الحساب (16 رقم)')),
              const SizedBox(height: 10),
              TextField(controller: amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
              const SizedBox(height: 10),
              TextField(controller: dayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'يوم الشهر (1-28)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final store = StoreScope.read(context);
      await runSafe(context, () async {
        await store.addStandingOrder(
          title: titleCtrl.text,
          toAccount: digitsOnly(toCtrl.text),
          amount: parseAmount(amountCtrl.text),
          day: int.tryParse(digitsOnly(dayCtrl.text)) ?? 1,
        );
        if (context.mounted) zSnack(context, 'تم حفظ أمر الدفع');
      });
    }
    titleCtrl.dispose();
    toCtrl.dispose();
    amountCtrl.dispose();
    dayCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final list = store.myStandingOrders();
    return Scaffold(
      appBar: AppBar(title: const Text('أمر دفع دائم')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        backgroundColor: ZColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('أمر جديد'),
      ),
      body: list.isEmpty
          ? const ZEmpty(text: 'لا يوجد أوامر دفع دائمة', icon: Icons.event_repeat)
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              itemBuilder: (c, i) {
                final s = list[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ZPanel(
                    child: Row(
                      children: [
                        const Icon(Icons.event_repeat, color: ZColors.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('يوم ${s.day} من الشهر · ${fmtMoney(s.amount)} ج.س · ${s.toAccount}', style: const TextStyle(color: ZColors.grey, fontSize: 11)),
                            ],
                          ),
                        ),
                        Switch(
                          value: s.active,
                          onChanged: (_) => runSafe(context, () => store.toggleStandingOrder(s.id)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ecommerce
// ---------------------------------------------------------------------------

class EcommerceScreen extends StatelessWidget {
  const EcommerceScreen({super.key});

  static const items = <MapEntry<String, double>>[
    MapEntry('تعبئة رصيد 500 ج.س', 500),
    MapEntry('تعبئة رصيد 1000 ج.س', 1000),
    MapEntry('كرت إنترنت 5GB', 1500),
    MapEntry('شاحن سريع', 3500),
  ];

  Future<void> _buy(BuildContext context, MapEntry<String, double> it) async {
    final store = StoreScope.read(context);
    final ok = await confirmSheet(context, 'تأكيد الشراء', [
      MapEntry('المنتج', it.key),
      MapEntry('السعر', '${fmtMoney(it.value)} ج.س'),
    ]);
    if (!ok || !context.mounted) return;
    await runSafe(context, () async {
      final tx = await store.ecommercePurchase(title: it.key, amount: it.value);
      if (!context.mounted) return;
      await showReceipt(context, title: 'تم الشراء', rows: [
        MapEntry('المنتج', it.key),
        MapEntry('المبلغ', '${fmtMoney(it.value)} ج.س'),
      ], reference: tx.reference);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التجارة الإلكترونية')),
      body: GridView.count(
        padding: const EdgeInsets.all(14),
        crossAxisCount: 2,
        childAspectRatio: 1.2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (final it in items)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _buy(context, it),
              child: ZPanel(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.shopping_bag_outlined, color: ZColors.green, size: 34),
                    const SizedBox(height: 8),
                    Text(it.key, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${fmtMoney(it.value)} ج.س', style: const TextStyle(color: ZColors.greenDark, fontWeight: FontWeight.w700, fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FX
// ---------------------------------------------------------------------------

class FxScreen extends StatefulWidget {
  const FxScreen({super.key});

  @override
  State<FxScreen> createState() => _FxScreenState();
}

class _FxScreenState extends State<FxScreen> {
  static const rates = <String, double>{
    'دولار USD': 13190,
    'يورو EUR': 14350,
    'ريال سعودي SAR': 3510,
    'درهم AED': 3590,
  };
  String _currency = rates.keys.first;
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _buy() async {
    final store = StoreScope.read(context);
    final foreign = parseAmount(_amountCtrl.text);
    final rate = rates[_currency]!;
    final cost = foreign * rate;
    if (foreign <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    final ok = await confirmSheet(context, 'شراء عملة', [
      MapEntry('العملة', _currency),
      MapEntry('المبلغ', '$foreign'),
      MapEntry('السعر', '${fmtMoney(rate)} ج.س'),
      MapEntry('التكلفة', '${fmtMoney(cost)} ج.س'),
    ]);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runSafe(context, () async {
      final tx = await store.fxPurchase(currency: _currency, foreignAmount: foreign, rate: rate);
      if (!mounted) return;
      await showReceipt(context, title: 'تم الشراء', rows: [
        MapEntry('العملة', _currency),
        MapEntry('المبلغ', '$foreign'),
        MapEntry('التكلفة', '${fmtMoney(cost)} ج.س'),
      ], reference: tx.reference);
      _amountCtrl.clear();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final rate = rates[_currency]!;
    return Scaffold(
      appBar: AppBar(title: const Text('خدمات العملات الأجنبية')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZPanel(
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: ZColors.grey),
                      SizedBox(width: 6),
                      Text('أسعار تجريبية (تقريبية)', style: TextStyle(color: ZColors.grey, fontSize: 12)),
                    ],
                  ),
                  const Divider(),
                  for (final e in rates.entries) _rateRow(e.key, e.value),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ZPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: const InputDecoration(labelText: 'العملة'),
                    items: rates.keys.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _currency = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ بالعملة الأجنبية')),
                  const SizedBox(height: 8),
                  Text('التكلفة: ${fmtMoney(parseAmount(_amountCtrl.text) * rate)} ج.س', style: const TextStyle(fontWeight: FontWeight.w700, color: ZColors.greenDark)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _busy ? null : _buy, child: const Text('شراء العملة')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rateRow(String name, double rate) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('${fmtMoney(rate)} ج.س', style: const TextStyle(fontWeight: FontWeight.w800, color: ZColors.greenDark)),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _changePassword(BuildContext context) async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل كلمة المرور'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الحالية')),
            const SizedBox(height: 10),
            TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final store = StoreScope.read(context);
      await runSafe(context, () async {
        await store.changePassword(oldPassword: oldCtrl.text, newPassword: newCtrl.text);
        if (context.mounted) zSnack(context, 'تم تغيير كلمة المرور');
      });
    }
    oldCtrl.dispose();
    newCtrl.dispose();
  }

  Future<void> _enrollFace(BuildContext context) async {
    final store = StoreScope.read(context);
    final acc = store.account;
    if (acc == null) return;
    final res = await Navigator.of(context).push<FaceVerificationResult>(
      MaterialPageRoute(builder: (_) => const FaceVerificationScreen()),
    );
    if (res == null || !context.mounted) return;
    await FaceStore.save(acc.number, res);
    await store.markFaceEnrolled(acc.number, faceId: res.faceId, liveness: res.liveness);
    if (context.mounted) zSnack(context, 'تم تفعيل الدخول بالوجه ✅');
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.account;
    if (acc == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(title: const Text('الضبط')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _menuTile(context, Icons.lock_outline, 'تعديل كلمة المرور', 'تغيير كلمة مرور الدخول', () => _changePassword(context)),
          _menuTile(context, Icons.face_retouching_natural, acc.faceEnrolled ? 'إعادة تسجيل الوجه' : 'تفعيل الدخول بالوجه', 'دخول سريع بالوجه بدون كلمة مرور', () => _enrollFace(context)),
          _menuTile(context, Icons.info_outline, 'عن التطبيق', 'بنك زايدة — نسخة تجريبية 1.0.0', () => zAlert(context, 'عن التطبيق', 'بنك زايدة — نسخة تجريبية 1.0.0.\nكل البيانات محفوظة على جهازك، ولا يوجد أي اتصال بأي بنك حقيقي.\nالاتصال بالإنترنت فقط لإرسال طلب فتح الحساب ومزامنة الحالة/الشحن.')),
          _menuTile(context, Icons.restart_alt, 'إعادة تعيين البيانات التجريبية', 'مسح الحسابات والعمليات المحفوظة على الجهاز', () async {
            final ok = await zConfirm(context, 'إعادة تعيين', 'سيتم مسح كل الحسابات والعمليات المحفوظة على هذا الجهاز. متأكد؟');
            if (ok && context.mounted) {
              await FaceStore.remove(acc.number);
              await store.resetAll();
            }
          }),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => store.logout(),
            style: FilledButton.styleFrom(backgroundColor: ZColors.red),
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
  }
}
