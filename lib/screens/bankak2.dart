import 'package:flutter/material.dart';

import '../main.dart';
import '../api.dart';
import '../store.dart';
import '../ui.dart';
import 'common.dart';
import 'bankak2_extra.dart';

const List<String> kFuelProviders = [
  'النيل للبترول',
  'إنجاز',
  'نبتة',
  'أول الرجى',
  'نوافل للبترول',
  'النحلة للبترول',
  'سوداغاز للبترول',
];

/// رصيد كاشي
class ZaidaKashiScreen extends StatefulWidget {
  const ZaidaKashiScreen({super.key});

  @override
  State<ZaidaKashiScreen> createState() => _ZaidaKashiScreenState();
}

class _ZaidaKashiScreenState extends State<ZaidaKashiScreen> {
  final _idCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _idCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_idCtrl.text.trim().isEmpty) {
      zSnack(context, 'ادخل رقم معرف كاشي', error: true);
      return;
    }
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _busy = false);
    await zAlert(context, 'رصيد كاشي', 'تم إرسال الطلب لرقم المعرف: ${_idCtrl.text.trim()}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('رصيد كاشي')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('ادخل رقم معرف كاشي', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ZColors.greenDark)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _idCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'رقم معرف كاشي', prefixIcon: Icon(Icons.tag, color: ZColors.green)),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: FilledButton(onPressed: _busy ? null : _send, child: const Text('إرسال'))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : () => Navigator.of(context).pop(),
                            child: const Text('إلغاء'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نموذج دفع فاتورة بجهة محددة مسبقاً (الوقود وغيرها).
class ZaidaPresetPayScreen extends StatefulWidget {
  const ZaidaPresetPayScreen({super.key, required this.category, required this.provider});

  final String category;
  final String provider;

  @override
  State<ZaidaPresetPayScreen> createState() => _ZaidaPresetPayScreenState();
}

class _ZaidaPresetPayScreenState extends State<ZaidaPresetPayScreen> {
  final _refCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _refCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    final ref = _refCtrl.text.trim();
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    if (ref.isEmpty) {
      zSnack(context, 'اكتب رقم المرجع أو رقم الحساب', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final tx = await store.payBill(category: widget.category, provider: widget.provider, reference: ref, amount: amount);
      if (!mounted) return;
      await showReceipt(
        context,
        title: 'تم الدفع',
        rows: [
          MapEntry('الخدمة', widget.category),
          MapEntry('الجهة', widget.provider),
          MapEntry('المرجع', ref),
          MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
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
      appBar: AppBar(title: Text(widget.provider)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.category, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: ZColors.greenDark)),
                const SizedBox(height: 4),
                Text(widget.provider, style: const TextStyle(fontSize: 14.5, color: ZColors.grey)),
                const SizedBox(height: 14),
                TextField(
                  controller: _refCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'رقم المرجع / رقم الحساب', prefixIcon: Icon(Icons.tag, color: ZColors.green)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'المبلغ (ج.س)', prefixIcon: Icon(Icons.payments_outlined, color: ZColors.green)),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _pay,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('تأكيد الدفع'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// الوقود — قائمة الموردين
class ZaidaFuelScreen extends StatelessWidget {
  const ZaidaFuelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الوقود')),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(14),
          itemBuilder: (_, i) => ZPanel(
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ZaidaPresetPayScreen(category: 'الوقود', provider: kFuelProviders[i])),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_gas_station_outlined, color: ZColors.green),
                  const SizedBox(width: 10),
                  Expanded(child: Text(kFuelProviders[i], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                  const Icon(Icons.chevron_left, color: ZColors.grey),
                ],
              ),
            ),
          ),
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemCount: kFuelProviders.length,
        ),
      ),
    );
  }
}

/// خدمات أخرى: رصيد Pay وتحويل لبنك آخر
class ZaidaOtherServicesScreen extends StatelessWidget {
  const ZaidaOtherServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('خدمات أخرى')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ZPanel(
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ZaidaPayBalanceScreen())),
                child: const Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, color: ZColors.green),
                    SizedBox(width: 10),
                    Expanded(child: Text('رصيد Pay', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    Icon(Icons.chevron_left, color: ZColors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ZPanel(
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ZaidaOtherBankScreen())),
                child: const Row(
                  children: [
                    Icon(Icons.account_balance_outlined, color: ZColors.green),
                    SizedBox(width: 10),
                    Expanded(child: Text('تحويل لبنك آخر', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    Icon(Icons.chevron_left, color: ZColors.grey),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ZaidaPayBalanceScreen extends StatefulWidget {
  const ZaidaPayBalanceScreen({super.key});

  @override
  State<ZaidaPayBalanceScreen> createState() => _ZaidaPayBalanceScreenState();
}

class _ZaidaPayBalanceScreenState extends State<ZaidaPayBalanceScreen> {
  final _phoneCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final tx = await store.mobilePayment(phone: _phoneCtrl.text.trim(), amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم شحن رصيد Pay', rows: [MapEntry('الهاتف', _phoneCtrl.text.trim()), MapEntry('المبلغ', '${fmtMoney(amount)} ج.س')], reference: tx.reference);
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
      appBar: AppBar(title: const Text('رصيد Pay')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _phoneCtrl, textDirection: TextDirection.ltr, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الموبايل')),
                const SizedBox(height: 12),
                TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _go, child: const Text('شحن الرصيد')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ZaidaOtherBankScreen extends StatefulWidget {
  const ZaidaOtherBankScreen({super.key});

  @override
  State<ZaidaOtherBankScreen> createState() => _ZaidaOtherBankScreenState();
}

class _ZaidaOtherBankScreenState extends State<ZaidaOtherBankScreen> {
  final _cardCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _cardCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final tx = await store.transferOtherBank(cardNumber: _cardCtrl.text.trim(), amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم التحويل', rows: [MapEntry('البطاقة', _cardCtrl.text.trim()), MapEntry('المبلغ', '${fmtMoney(amount)} ج.س')], reference: tx.reference);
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
      appBar: AppBar(title: const Text('تحويل لبنك آخر')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('باستخدام رقم البطاقة', style: TextStyle(fontSize: 14.5, color: ZColors.grey)),
                const SizedBox(height: 10),
                TextField(controller: _cardCtrl, textDirection: TextDirection.ltr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم البطاقة')),
                const SizedBox(height: 12),
                TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (ج.س)')),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _go, child: const Text('تحويل')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// المعاملات السابقة
class ZaidaHistoryScreen extends StatefulWidget {
  const ZaidaHistoryScreen({super.key});

  @override
  State<ZaidaHistoryScreen> createState() => _ZaidaHistoryScreenState();
}

class _ZaidaHistoryScreenState extends State<ZaidaHistoryScreen> {
  String _type = 'كل العمليات';
  int _limit = 8;

  String _monthOf(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return '';
    const names = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    return '${names[d.month - 1]} ${d.year}';
  }

  Future<void> _pickType(List<String> types) async {
    final q = TextEditingController();
    String? chosen;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final filtered = types.where((t) => q.text.trim().isEmpty || t.contains(q.text.trim())).toList();
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom, top: 12),
            child: SizedBox(
              height: 420,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: q,
                      onChanged: (_) => setSheet(() {}),
                      decoration: const InputDecoration(labelText: 'اختار نوع الخدمة'),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final t in filtered)
                          RadioListTile<String>(
                            value: t,
                            groupValue: _type,
                            title: Text(t, style: const TextStyle(fontSize: 14.5)),
                            onChanged: (v) {
                              chosen = v;
                              Navigator.of(c).pop();
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (chosen != null && mounted) setState(() => _type = chosen!);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    var rows = store.myTxns();
    if (_type != 'كل العمليات') rows = rows.where((t) => t.title.contains(_type)).toList();
    final shown = rows.take(_limit).toList();
    final groups = <String, List<Txn>>{};
    for (final t in shown) {
      groups.putIfAbsent(_monthOf(t.date), () => []).add(t);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('المعاملات السابقة')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: InkWell(
                onTap: () => _pickType(['كل العمليات', 'تحويل', 'فاتورة', 'سحب', 'إيداع', 'وديعة', 'Pay']),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFD5E0DA))),
                  child: Row(
                    children: [
                      const Icon(Icons.filter_list, color: ZColors.green, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_type, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                      const Icon(Icons.expand_more, color: ZColors.grey),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const ZEmpty(text: 'ما في معاملات في هذا النوع')
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        for (final g in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(g.key, style: const TextStyle(fontWeight: FontWeight.w800, color: ZColors.greenDark, fontSize: 15.5)),
                          ),
                          for (final t in g.value)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                                        const SizedBox(height: 2),
                                        Text('${fmtDate(t.date)} — ${t.reference}', style: const TextStyle(fontSize: 12.5, color: ZColors.grey)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${t.amount >= 0 ? '+' : ''}${fmtMoney(t.amount)} ج.س',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: t.amount >= 0 ? ZColors.green : ZColors.red),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        if (rows.length > _limit)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: TextButton(
                              onPressed: () => setState(() => _limit += 8),
                              child: const Text('المزيد ↓'),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// إدارة المستفيدين — الفئات
class ZaidaBeneficiariesManageScreen extends StatelessWidget {
  const ZaidaBeneficiariesManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const cats = [
      ['تحويلات لحسابات بنك زايدة', Icons.account_balance_wallet_outlined],
      ['سحب بدون بطاقة', Icons.credit_card_outlined],
      ['الدفع عبر الموبايل', Icons.phone_iphone],
      ['فواتير', Icons.receipt_long],
      ['تحويل لبنك آخر', Icons.account_balance_outlined],
      ['تحويل العملات الأجنبية', Icons.currency_exchange],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة المستفيدين')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            for (final c in cats) ...[
              ZPanel(
                child: Row(
                  children: [
                    Icon(c[1] as IconData, color: ZColors.green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(c[0] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    const Icon(Icons.chevron_left, color: ZColors.grey),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// طلب الودائع الاستثمارية
class ZaidaDepositRequestScreen extends StatefulWidget {
  const ZaidaDepositRequestScreen({super.key});

  @override
  State<ZaidaDepositRequestScreen> createState() => _ZaidaDepositRequestScreenState();
}

class _ZaidaDepositRequestScreenState extends State<ZaidaDepositRequestScreen> {
  final _amountCtrl = TextEditingController();
  int _months = 1;
  bool _autoRenew = true;
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<bool> _acceptTerms() async {
    bool ok = false;
    final res = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('الشروط والقوانين'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      '1. الوديعة لأجل مربوطة بمدة محددة تختارها عند الطلب.\n2. أقل مبلغ للوديعة 5000 جنيه.\n3. لا يمكن سحب الوديعة قبل نهاية المدة إلا بموافقة الإدارة.\n4. التجديد التلقائي يعني تمديد الوديعة لنفس المدة عند انتهائها.\n5. الأرباح تُحسب حسب سياسة بنك زايدة المعتمدة.\n6. الوديعة تفتح بعد موافقة الإدارة.',
                      style: TextStyle(fontSize: 14.5, height: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(value: ok, onChanged: (v) => setD(() => ok = v ?? false)),
                    const Expanded(child: Text('أوافق على الشروط والقوانين', style: TextStyle(fontSize: 14.5))),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا أوافق')),
            FilledButton(
              onPressed: ok ? () => Navigator.pop(c, true) : null,
              child: const Text('موافق'),
            ),
          ],
        ),
      ),
    );
    return res == true;
  }

  Future<void> _submit() async {
    final store = StoreScope.read(context);
    final amount = parseAmount(_amountCtrl.text);
    if (amount < 5000) {
      zSnack(context, 'أقل مبلغ للوديعة 5000 جنيه', error: true);
      return;
    }
    final accepted = await _acceptTerms();
    if (!accepted || !mounted) return;
    setState(() => _busy = true);
    try {
      final d = await store.createDeposit(amount: amount, months: _months);
      if (!mounted) return;
      await zAlert(context, 'طلب وديعة', 'تم إنشاء الوديعة بمبلغ ${fmtMoney(amount)} ج.س لمدة $_months شهر.${_autoRenew ? ' التجديد التلقائي مفعّل.' : ''}');
      if (mounted) Navigator.of(context).pop();
      // keep reference used for clarity
      debugPrint('deposit ${d.id}');
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final acc = StoreScope.of(context).account;
    return Scaffold(
      appBar: AppBar(title: const Text('طلب الودائع الاستثمارية')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ZPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: acc?.number,
                  decoration: const InputDecoration(labelText: 'اختر الحساب'),
                  items: [
                    if (acc != null) DropdownMenuItem(value: acc.number, child: Text('حساب توفير — ${acc.number}')),
                  ],
                  onChanged: (_) {},
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _months,
                  decoration: const InputDecoration(labelText: 'اختر مدة الوديعة'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('شهر')),
                    DropdownMenuItem(value: 3, child: Text('3 أشهر')),
                    DropdownMenuItem(value: 6, child: Text('6 أشهر')),
                    DropdownMenuItem(value: 12, child: Text('سنة')),
                  ],
                  onChanged: (v) => setState(() => _months = v ?? 1),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'أدخل المبلغ (أقل مبلغ 5000 جنيه)'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('تجديد تلقائي', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    Switch(value: _autoRenew, onChanged: (v) => setState(() => _autoRenew = v)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('تأكيد'))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شاشة التحويلات — تبويب المستفيدين / دفع مباشر
class ZaidaTransfersScreen extends StatelessWidget {
  const ZaidaTransfersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تحويلات'),
          bottom: const TabBar(
            tabs: [Tab(text: 'المستفيدين'), Tab(text: 'دفع مباشر')],
            indicatorColor: ZColors.gold,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
          ),
        ),
        body: const SafeArea(
          child: TabBarView(children: [_BeneficiariesTab(), _DirectPayTab()]),
        ),
      ),
    );
  }
}

class _BeneficiariesTab extends StatelessWidget {
  const _BeneficiariesTab();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final list = store.myBeneficiaries();
    if (list.isEmpty) return const ZEmpty(text: 'ما في مستفيدين محفوظين');
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final b = list[i];
        return ZPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              const SizedBox(height: 2),
              Text('الحساب- ${b.accountNumber}', style: const TextStyle(fontSize: 13.5, color: ZColors.grey), textDirection: TextDirection.ltr),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ZaidaSendToScreen(target: b.accountNumber)),
                ),
                child: const Text('تحويل'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DirectPayTab extends StatefulWidget {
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
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ZColors.greenDark)),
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
            Expanded(child: Text(body, style: const TextStyle(color: Colors.white, height: 1.6, fontSize: 14.5))),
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
          SizedBox(width: 92, child: Text(label, style: const TextStyle(fontSize: 13.5, color: ZColors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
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
                    child: Text(_err, style: const TextStyle(fontSize: 13.5, color: ZColors.red, fontWeight: FontWeight.w700)),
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
