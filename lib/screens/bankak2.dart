import 'package:flutter/material.dart';

import '../main.dart';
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
                    const Text('ادخل رقم معرف كاشي', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: ZColors.greenDark)),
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
                Text(widget.category, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: ZColors.greenDark)),
                const SizedBox(height: 4),
                Text(widget.provider, style: const TextStyle(fontSize: 13, color: ZColors.grey)),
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
                  Expanded(child: Text(kFuelProviders[i], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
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
                    Expanded(child: Text('رصيد Pay', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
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
                    Expanded(child: Text('تحويل لبنك آخر', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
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
                const Text('باستخدام رقم البطاقة', style: TextStyle(fontSize: 13, color: ZColors.grey)),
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
                            title: Text(t, style: const TextStyle(fontSize: 13)),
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
                      Expanded(child: Text(_type, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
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
                            child: Text(g.key, style: const TextStyle(fontWeight: FontWeight.w800, color: ZColors.greenDark, fontSize: 14)),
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
                                        Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                        const SizedBox(height: 2),
                                        Text('${fmtDate(t.date)} — ${t.reference}', style: const TextStyle(fontSize: 11, color: ZColors.grey)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${t.amount >= 0 ? '+' : ''}${fmtMoney(t.amount)} ج.س',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: t.amount >= 0 ? ZColors.green : ZColors.red),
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
                    Expanded(child: Text(c[0] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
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
                      style: TextStyle(fontSize: 13, height: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(value: ok, onChanged: (v) => setD(() => ok = v ?? false)),
                    const Expanded(child: Text('أوافق على الشروط والقوانين', style: TextStyle(fontSize: 13))),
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
                    const Expanded(child: Text('تجديد تلقائي', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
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
              Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 2),
              Text('الحساب- ${b.accountNumber}', style: const TextStyle(fontSize: 12, color: ZColors.grey), textDirection: TextDirection.ltr),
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

class _DirectPayTabState extends State<_DirectPayTab> {
  final _accCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _accCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final acc = digitsOnly(_accCtrl.text);
    if (acc.length != 6) {
      zSnack(context, 'رقم الحساب لازم 6 أرقام', error: true);
      return;
    }
    final store = StoreScope.read(context);
    final amount = await askAmountZ(context);
    if (amount == null || amount <= 0 || !mounted) return;
    setState(() => _busy = true);
    try {
      final tx = await store.transferToZaida(toNumber: acc, amount: amount);
      if (!mounted) return;
      await showReceipt(context, title: 'تم التحويل', rows: [MapEntry('إلى حساب', acc), MapEntry('المبلغ', '${fmtMoney(amount)} ج.س')], reference: tx.reference);
      _accCtrl.clear();
    } on StoreException catch (e) {
      if (mounted) zSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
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
                    labelText: 'أدخل رقم الحساب (6 أرقام)',
                    counterText: '',
                    prefixIcon: Icon(Icons.qr_code_2, color: ZColors.green),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _busy ? null : _send, child: const Text('إرسال')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
