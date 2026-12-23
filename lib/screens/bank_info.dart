import 'package:flutter/material.dart';

import '../ui.dart';

/// صفحة تعريفية عن «بنك زايدة» — معلومات الخدمة فقط.
class BankInfoScreen extends StatelessWidget {
  const BankInfoScreen({super.key});

  static const List<List<String>> _rows = [
    ['الحساب', 'رقم حساب من 16 رقم بيوصلك بعد إنشاء الحساب، وتدخل بيه مع كلمة المرور أو بالوجه.'],
    ['التحويلات', 'تحويل بين حسابات بنك زايدة لحظياً، مع رقم مرجعي لكل عملية في سجل المعاملات.'],
    ['المحفظة', 'تشحن من محفظة زايدة لبنك زايدة، وتستلم من بنك زايدة لمحفظتك — 1 Z = 1000 ج.س.'],
    ['البطاقات والمستفيدون', 'تحفظ مستفيديك وبطاقاتك داخل الحساب، وتقدر تجمّد أي بطاقة بضغطة.'],
    ['الأمان', 'الجلسة تنتهي بعد 10 دقائق، والحساب بيتوقف لو حاول حد يدخل بكلمة مرور غلط متكررة.'],
    ['الموافقة', 'كل حساب جديد بيحتاج موافقة المشرف قبل فتحه — بتوصلك رسالة أول ما يتم القبول.'],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بنك زايدة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ZPanel(
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(color: ZColors.greenSoft, shape: BoxShape.circle),
                    child: const Icon(Icons.account_balance, color: ZColors.green, size: 34),
                  ),
                  const SizedBox(height: 8),
                  const Text('بنك زايدة', style: TextStyle(fontSize: 22.5, fontWeight: FontWeight.w900, color: ZColors.greenDark)),
                  const SizedBox(height: 4),
                  const Text('خدمات مالية رقمية من زايدة — حساب، تحويلات، بطاقات، ومستفيدون.', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey, fontSize: 14.5, height: 1.6)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final r in _rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ZColors.greenDark)),
                      const SizedBox(height: 6),
                      Text(r[1], style: const TextStyle(height: 1.6, fontSize: 14.5)),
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