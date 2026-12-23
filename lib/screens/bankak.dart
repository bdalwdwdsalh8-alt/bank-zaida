import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../main.dart';
import '../store.dart';
import '../ui.dart';
import 'common.dart';

/// شاشة «تفاصيل الحساب»: كروت الحساب (توفير + ودائع لأجل شهر) مع كشف الحساب ورمز الدفع السريع.
class ZaidaAccountDetailsScreen extends StatelessWidget {
  const ZaidaAccountDetailsScreen({super.key});

  String _iban(String number) {
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    final body = ('SD00$digits').padRight(22, '0').substring(0, 22).toUpperCase();
    final groups = <String>[];
    for (var i = 0; i < body.length; i += 4) {
      groups.add(body.substring(i, i + 4 > body.length ? body.length : i + 4));
    }
    return groups.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.account;
    if (acc == null) return const Scaffold(body: SizedBox.shrink());
    final deposits = store.myDeposits();
    final depositTotal = deposits.fold<double>(0, (s, d) => s + d.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الحساب')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _AccountCard(
              title: 'حساب توفير',
              number: acc.number,
              balance: fmtMoney(acc.balance),
              iban: _iban(acc.number),
              icon: Icons.savings_outlined,
              onStatement: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ZaidaStatementScreen(accountNumber: acc.number, title: 'كشف حساب توفير')),
              ),
              onQr: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ZaidaQuickPayScreen(accountNumber: acc.number, holder: acc.name, title: 'حساب توفير')),
              ),
            ),
            const SizedBox(height: 12),
            _AccountCard(
              title: 'حسابات الودائع لأجل - شهر',
              number: deposits.isEmpty ? '—' : deposits.first.account,
              balance: fmtMoney(depositTotal),
              iban: deposits.isEmpty ? '—' : _iban(deposits.first.account),
              icon: Icons.lock_clock,
              subtitle: deposits.isEmpty ? 'ما في ودائع نشطة حالياً' : '${deposits.length} وديعة',
              onStatement: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ZaidaStatementScreen(accountNumber: acc.number, title: 'كشف حساب الودائع')),
              ),
              onQr: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ZaidaQuickPayScreen(accountNumber: acc.number, holder: acc.name, title: 'الودائع لأجل')),
              ),
            ),
            const SizedBox(height: 12),
            ZPanel(
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: ZColors.green, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'كشف الحساب يعرض حركات الحساب حسب الفترة المختارة. رمز الدفع السريع QR يتيح لأي حد يستلم لك فلوس على نفس رقم الحساب.',
                      style: TextStyle(fontSize: 13.5, height: 1.6, color: ZColors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.title,
    required this.number,
    required this.balance,
    required this.iban,
    required this.icon,
    required this.onStatement,
    required this.onQr,
    this.subtitle,
  });

  final String title;
  final String number;
  final String balance;
  final String iban;
  final IconData icon;
  final VoidCallback onStatement;
  final VoidCallback onQr;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [ZColors.greenDark, ZColors.greenMid], begin: Alignment.topRight, end: Alignment.bottomLeft),
        boxShadow: [BoxShadow(color: ZColors.green.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: ZColors.gold, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (subtitle != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: ZColors.gold, borderRadius: BorderRadius.circular(20)),
                  child: Text(subtitle!, style: const TextStyle(color: ZColors.greenDark, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(balance, style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          const Text('ج.س', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
          const SizedBox(height: 12),
          _kv('رقم الحساب', _group(number)),
          const SizedBox(height: 4),
          _kv('IBAN', iban),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onStatement,
                  icon: const Icon(Icons.receipt_long, size: 18),
                  label: const Text('عرض كشف الحساب'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onQr,
                  icon: const Icon(Icons.qr_code_2, size: 18),
                  label: const Text('رمز الدفع السريع QR'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ZColors.greenDark,
                    backgroundColor: ZColors.gold,
                    side: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _group(String raw) {
    final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final out = <String>[];
    for (var i = 0; i < d.length; i += 4) {
      out.add(d.substring(i, i + 4 > d.length ? d.length : i + 4));
    }
    return out.join(' ');
  }

  Widget _kv(String k, String v) {
    return Row(
      children: [
        Text(k, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            v,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
          ),
        ),
      ],
    );
  }
}

/// رمز الدفع السريع QR — يشارك رقم الحساب لاستلام الأموال.
class ZaidaQuickPayScreen extends StatelessWidget {
  const ZaidaQuickPayScreen({super.key, required this.accountNumber, required this.holder, this.title = ''});

  final String accountNumber;
  final String holder;
  final String title;

  String get _payload => 'ZAIDABANK|$accountNumber|$holder';

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _payload));
    if (context.mounted) zSnack(context, 'تم نسخ رمز الدفع — ابعته لصاحبك');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('رمز الدفع السريع QR')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZPanel(
                child: Column(
                  children: [
                    const Text(
                      'شارك رمز الدفع السريع QR الخاص بك لاستلام الأموال على حسابك المصرفي',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15.5, height: 1.6, fontWeight: FontWeight.w700, color: ZColors.greenDark),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: ZColors.greenSoft, width: 2)),
                      child: QrImageView(
                        data: _payload,
                        version: QrVersions.auto,
                        size: 220,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ZColors.greenDark),
                        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: ZColors.greenDark),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      __group(accountNumber),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: ZColors.greenDark),
                    ),
                    const SizedBox(height: 2),
                    Text(holder, style: const TextStyle(fontSize: 14.5, color: ZColors.grey)),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(title, style: const TextStyle(fontSize: 13.5, color: ZColors.grey)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _copy(context),
                      icon: const Icon(Icons.share),
                      label: const Text('مشاركة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copy(context),
                      icon: const Icon(Icons.download),
                      label: const Text('تحميل'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String __group(String raw) {
    final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final out = <String>[];
    for (var i = 0; i < d.length; i += 4) {
      out.add(d.substring(i, i + 4 > d.length ? d.length : i + 4));
    }
    return out.join(' ');
  }
}

/// كشف الحساب مع فلاتر التاريخ والتحميل والبريد الإلكتروني.
class ZaidaStatementScreen extends StatefulWidget {
  const ZaidaStatementScreen({super.key, required this.accountNumber, this.title = 'كشف الحساب'});

  final String accountNumber;
  final String title;

  @override
  State<ZaidaStatementScreen> createState() => _ZaidaStatementScreenState();
}

class _ZaidaStatementScreenState extends State<ZaidaStatementScreen> {
  String _filter = '30';
  DateTime? _from;
  DateTime? _to;

  List<Txn> _rows(AppStore store) {
    final all = store.myTxns();
    final now = DateTime.now();
    bool inside(Txn t) {
      final d = DateTime.tryParse(t.date) ?? now;
      if (_filter == 'custom') {
        final fromOk = _from == null || !d.isBefore(DateTime(_from!.year, _from!.month, _from!.day));
        final toOk = _to == null || d.isBefore(DateTime(_to!.year, _to!.month, _to!.day).add(const Duration(days: 1)));
        return fromOk && toOk;
      }
      if (_filter == '3m') return d.isAfter(now.subtract(const Duration(days: 92)));
      if (_filter == '30') return d.isAfter(now.subtract(const Duration(days: 30)));
      if (_filter == '7') return d.isAfter(now.subtract(const Duration(days: 7)));
      return true;
    }

    final list = all.where(inside).toList();
    if (_filter == '5') return list.take(5).toList();
    return list;
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final from = await showDatePicker(
      context: context,
      initialDate: _from ?? now.subtract(const Duration(days: 30)),
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      helpText: 'من تاريخ',
    );
    if (from == null || !mounted) return;
    final to = await showDatePicker(
      context: context,
      initialDate: _to ?? now,
      firstDate: from,
      lastDate: now,
      helpText: 'إلى تاريخ',
    );
    setState(() {
      _from = from;
      _to = to ?? now;
      _filter = 'custom';
    });
  }

  String _statementText(List<Txn> rows, String name) {
    final b = StringBuffer();
    b.writeln('كشف حساب — بنك زايدة');
    b.writeln('الحساب: ${widget.accountNumber}');
    b.writeln('الاسم: $name');
    b.writeln('تاريخ الطباعة: ${fmtDate(DateTime.now().toIso8601String())}');
    b.writeln('---');
    for (final t in rows) {
      b.writeln('${fmtDate(t.date)} | ${t.title} | ${fmtMoney(t.amount)} ج.س | ${t.reference}');
    }
    b.writeln('---');
    b.writeln('عدد الحركات: ${rows.length}');
    return b.toString();
  }

  Future<void> _download(List<Txn> rows, String name) async {
    await Clipboard.setData(ClipboardData(text: _statementText(rows, name)));
    if (mounted) zSnack(context, 'تم تجهيز كشف الحساب ونسخه — الصقه في أي تطبيق ملاحظات أو بريد');
  }

  Future<void> _email(List<Txn> rows, String name, String address) async {
    await Clipboard.setData(ClipboardData(text: _statementText(rows, name)));
    if (!mounted) return;
    await zAlert(
      context,
      'البريد الإلكتروني',
      'تم نسخ كشف الحساب. بريد الحساب: ${address.isEmpty ? 'غير مسجّل' : address}\nافتح بريدك والصق الكشف لترسله لنفسك.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.account;
    if (acc == null) return const Scaffold(body: SizedBox.shrink());
    final rows = _rows(store);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  _chip('3m', 'آخر 3 أشهر'),
                  _chip('30', 'آخر 30 يوم'),
                  _chip('7', 'آخر 7 أيام'),
                  _chip('5', 'آخر 5 معاملات'),
                  _chip('custom', 'تحديد التاريخ', onTap: _pickRange),
                ],
              ),
            ),
            if (_from != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'من ${fmtDate(_from!.toIso8601String())} إلى ${fmtDate((_to ?? DateTime.now()).toIso8601String())}',
                        style: const TextStyle(fontSize: 13.5, color: ZColors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: rows.isEmpty
                  ? const ZEmpty(text: 'ما في حركات في الفترة المختارة')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final t = rows[i];
                        final pos = t.amount >= 0;
                        return Container(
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
                                    Text(fmtDate(t.date), style: const TextStyle(fontSize: 12.5, color: ZColors.grey)),
                                  ],
                                ),
                              ),
                              Text(
                                '${pos ? '+' : ''}${fmtMoney(t.amount)}',
                                style: TextStyle(fontWeight: FontWeight.w800, color: pos ? ZColors.green : ZColors.red, fontSize: 14.5),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _download(rows, acc.name),
                      icon: const Icon(Icons.download),
                      label: const Text('تحميل'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _email(rows, acc.name, acc.email),
                      icon: const Icon(Icons.email_outlined),
                      label: const Text('البريد الإلكتروني'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String id, String label, {Future<void> Function()? onTap}) {
    final active = _filter == id;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 13.5, color: active ? Colors.white : ZColors.greenDark)),
        selected: active,
        selectedColor: ZColors.green,
        backgroundColor: ZColors.greenSoft,
        onSelected: (_) {
          if (onTap != null) {
            onTap();
          } else {
            setState(() => _filter = id);
          }
        },
      ),
    );
  }
}

/// «دفع فواتير» — تبويب فواتير / دفع مباشر وفئات الفواتير.
class ZaidaBillsScreen extends StatelessWidget {
  const ZaidaBillsScreen({super.key});

  static const Map<String, List<String>> billers = {
    'اتصالات/إنترنت': ['ام تي ان MTN', 'سوداني', 'زين', 'كنار'],
    'شراء الكهرباء': ['الشركة السودانية للكهرباء'],
    'التعليم': ['جامعة الخرطوم', 'جامعة النيلين', 'مدارس خاصة'],
    'خطوط الطيران': ['بدر للطيران', 'تاركو للطيران', 'الخطوط الجوية السودانية'],
    'خدمات حكومية': ['وزارة المالية', 'سجل مدني', 'رسوم حكومية'],
    'التسوق عبر الإنترنت': ['متجر إلكتروني'],
    'وسائل النقل': ['مواصلات'],
    'الوقود': ['محطة وقود'],
    'التبرعات': ['جمعية خيرية'],
    'خدمات أخرى': ['أخرى'],
  };

  static const Map<String, IconData> icons = {
    'اتصالات/إنترنت': Icons.wifi,
    'شراء الكهرباء': Icons.bolt,
    'التعليم': Icons.school_outlined,
    'خطوط الطيران': Icons.flight_takeoff,
    'خدمات حكومية': Icons.account_balance_outlined,
    'التسوق عبر الإنترنت': Icons.shopping_bag_outlined,
    'وسائل النقل': Icons.directions_bus_outlined,
    'الوقود': Icons.local_gas_station_outlined,
    'التبرعات': Icons.volunteer_activism,
    'خدمات أخرى': Icons.more_horiz,
  };

  Widget _tab(BuildContext context, {required bool direct}) {
    final items = billers.keys.toList();
    return GridView.count(
      padding: const EdgeInsets.all(14),
      crossAxisCount: 3,
      childAspectRatio: 0.95,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final k in items)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ZaidaBillerScreen(category: k, direct: direct),
              ),
            ),
            child: Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(color: ZColors.greenSoft, shape: BoxShape.circle),
                    child: Icon(icons[k] ?? Icons.payments_outlined, color: ZColors.green, size: 24),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      k,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('دفع فواتير'),
          bottom: const TabBar(
            tabs: [Tab(text: 'فواتير'), Tab(text: 'دفع مباشر')],
            indicatorColor: ZColors.gold,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [_tab(context, direct: false), _tab(context, direct: true)],
          ),
        ),
      ),
    );
  }
}

/// نموذج دفع فاتورة: الجهة، رقم المرجع، المبلغ — يخصم من الحساب ويسجل الحركة.
class ZaidaBillerScreen extends StatefulWidget {
  const ZaidaBillerScreen({super.key, required this.category, this.direct = false});

  final String category;
  final bool direct;

  @override
  State<ZaidaBillerScreen> createState() => _ZaidaBillerScreenState();
}

class _ZaidaBillerScreenState extends State<ZaidaBillerScreen> {
  final _refCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  late String _provider = ZaidaBillsScreen.billers[widget.category]!.first;
  bool _busy = false;

  @override
  void dispose() {
    _refCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final store = StoreScope.read(context);
    final acc = store.account;
    if (acc == null) return;
    final amount = parseAmount(_amountCtrl.text);
    final ref = _refCtrl.text.trim();
    if (amount <= 0) {
      zSnack(context, 'اكتب مبلغ صحيح', error: true);
      return;
    }
    if (ref.isEmpty) {
      zSnack(context, 'اكتب رقم المرجع أو الحساب', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final tx = await store.payBill(
        category: widget.category,
        provider: _provider,
        reference: ref,
        amount: amount,
      );
      if (!mounted) return;
      await showReceipt(
        context,
        title: 'تم الدفع',
        rows: [
          MapEntry('الخدمة', widget.category),
          MapEntry('الجهة', _provider),
          MapEntry('المرجع', ref),
          MapEntry('المبلغ', '${fmtMoney(amount)} ج.س'),
          MapEntry('الرصيد بعد العملية', '${fmtMoney(acc.balance)} ج.س'),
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
    final options = ZaidaBillsScreen.billers[widget.category]!;
    return Scaffold(
      appBar: AppBar(title: Text(widget.category)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.direct ? 'دفع مباشر' : 'دفع فاتورة',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: ZColors.greenDark),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _provider,
                      decoration: const InputDecoration(labelText: 'الجهة / المزوّد'),
                      items: [
                        for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _provider = v);
                      },
                    ),
                    const SizedBox(height: 12),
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
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('تأكيد الدفع'),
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
