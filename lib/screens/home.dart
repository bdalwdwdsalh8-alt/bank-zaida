import 'package:flutter/material.dart';

import '../main.dart';
import '../ui.dart';
import 'bankak.dart';
import 'bankak2.dart';
import 'features.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  Future<void> _sync() async {
    if (!mounted) return;
    final store = StoreScope.read(context);
    final acc = store.account;
    if (acc == null) return;
    await store.syncAccount(acc.number);
    if (!mounted) return;
    final s = StoreScope.read(context);
    final a = s.account;
    if (a != null && (a.status == 'banned' || a.status == 'rejected' || a.status == 'pending')) {
      zSnack(
        context,
        a.status == 'banned'
            ? 'تم حظر الحساب — تواصل مع الإدارة'
            : (a.status == 'rejected' ? 'تم رفض طلب فتح الحساب' : 'حسابك لسه ناطر موافقة المشرف'),
        error: true,
      );
      await s.logout();
    }
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _logout() async {
    final ok = await zConfirm(context, 'تسجيل الخروج', 'تريد تسجيل الخروج من حسابك؟');
    if (ok && mounted) {
      await StoreScope.read(context).logout();
    }
  }

  void _notifications() {
    final store = StoreScope.of(context);
    final list = store.myTxns().take(15).toList();
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('الإشعارات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('لا توجد إشعارات', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey)),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final t in list)
                        ListTile(
                          dense: true,
                          leading: Icon(t.amount >= 0 ? Icons.arrow_downward : Icons.arrow_upward, color: t.amount >= 0 ? ZColors.green : ZColors.red),
                          title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          subtitle: Text(fmtDate(t.date), style: const TextStyle(fontSize: 11)),
                          trailing: Text('${t.amount >= 0 ? '+' : ''}${fmtMoney(t.amount)}', style: TextStyle(fontWeight: FontWeight.w800, color: t.amount >= 0 ? ZColors.green : ZColors.red)),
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

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.account;
    if (acc == null) return const SizedBox.shrink();
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final firstName = acc.name.split(' ').first;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _sync,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$greet، $firstName', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ZColors.greenDark)),
                        Text('بنك زايدة — بنك زايدة', style: TextStyle(fontSize: 11, color: ZColors.grey.withValues(alpha: 0.9))),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.notifications_none, color: ZColors.greenDark),
                    onPressed: _notifications,
                  ),
                  IconButton(
                    icon: const Icon(Icons.power_settings_new, color: ZColors.red),
                    onPressed: _logout,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(colors: [ZColors.greenDark, ZColors.greenMid], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  boxShadow: [BoxShadow(color: ZColors.green.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('الرصيد المتاح', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: ZColors.gold, borderRadius: BorderRadius.circular(20)),
                          child: const Text('تجريبي', style: TextStyle(color: ZColors.greenDark, fontSize: 10, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${fmtMoney(acc.balance)} ج.س',
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined, color: Colors.white70, size: 15),
                        const SizedBox(width: 6),
                        Text(acc.number, textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white70, fontSize: 13, letterSpacing: 0.8)),
                        const Spacer(),
                        if (acc.frozen)
                          const Text('موقوف', style: TextStyle(color: ZColors.goldSoft, fontWeight: FontWeight.w800, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
              if (acc.frozen) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFFFE9E9), borderRadius: BorderRadius.circular(12)),
                  child: const Text('الحساب موقوف — العمليات متوقفة حالياً. تواصل مع الإدارة.', textAlign: TextAlign.center, style: TextStyle(color: ZColors.red, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ],
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.92,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  ZTileButton(icon: Icons.swap_horiz, label: 'تحويلات', onTap: () => _open(const ZaidaTransfersScreen())),
                  ZTileButton(icon: Icons.receipt_long, label: 'دفع فواتير', onTap: () => _open(const ZaidaBillsScreen())),
                  ZTileButton(icon: Icons.wallet, label: 'رصيد كاشي', onTap: () => _open(const ZaidaKashiScreen())),
                  ZTileButton(icon: Icons.local_gas_station_outlined, label: 'الوقود', onTap: () => _open(const ZaidaFuelScreen())),
                  ZTileButton(icon: Icons.more_horiz, label: 'خدمات أخرى', onTap: () => _open(const ZaidaOtherServicesScreen())),
                  ZTileButton(icon: Icons.account_balance_wallet_outlined, label: 'تفاصيل الحساب', onTap: () => _open(const ZaidaAccountDetailsScreen())),
                  ZTileButton(icon: Icons.local_atm, label: 'سحب بدون بطاقة', onTap: () => _open(const CardlessWithdrawScreen())),
                  ZTileButton(icon: Icons.qr_code_2, label: 'بنك زايدة PAY', onTap: () => _open(const PayQrScreen())),
                  ZTileButton(icon: Icons.savings_outlined, label: 'طلب الودائع الاستثمارية', onTap: () => _open(const ZaidaDepositRequestScreen())),
                  ZTileButton(icon: Icons.people_alt_outlined, label: 'إدارة المستفيدين', onTap: () => _open(const ZaidaBeneficiariesManageScreen())),
                  ZTileButton(icon: Icons.history, label: 'المعاملات السابقة', onTap: () => _open(const ZaidaHistoryScreen())),
                  ZTileButton(icon: Icons.credit_card, label: 'إدارة البطاقات', onTap: () => _open(const CardsScreen())),
                  ZTileButton(icon: Icons.assignment_outlined, label: 'طلبات', onTap: () => _open(const RequestsScreen())),
                  ZTileButton(icon: Icons.event_repeat, label: 'أمر دفع دائم', onTap: () => _open(const StandingOrdersScreen())),
                  ZTileButton(icon: Icons.settings_outlined, label: 'الضبط', onTap: () => _open(const SettingsScreen())),
                  ZTileButton(icon: Icons.shopping_bag_outlined, label: 'التجارة الإلكترونية', onTap: () => _open(const EcommerceScreen())),
                  ZTileButton(icon: Icons.currency_exchange, label: 'خدمات العملات الأجنبية', onTap: () => _open(const FxScreen())),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
