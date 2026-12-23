import 'package:flutter/material.dart';

class ZColors {
  static const greenDark = Color(0xFF0B3D2E);
  static const green = Color(0xFF0F5C42);
  static const greenMid = Color(0xFF17845C);
  static const greenSoft = Color(0xFFE6F2EB);
  static const gold = Color(0xFFD4AF37);
  static const goldSoft = Color(0xFFF6E9BF);
  static const ink = Color(0xFF10231C);
  static const grey = Color(0xFF6B7C74);
  static const bg = Color(0xFFF3F7F4);
  static const red = Color(0xFFC62828);
}

ThemeData zTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Tajawal',
    colorScheme: ColorScheme.fromSeed(seedColor: ZColors.green).copyWith(
      primary: ZColors.green,
      secondary: ZColors.gold,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: ZColors.bg,
  );
  final scaled = base.textTheme.apply(
    fontFamily: 'Tajawal',
    fontSizeFactor: 1.14,
    bodyColor: ZColors.ink,
    displayColor: ZColors.ink,
  );
  final textTheme = scaled.copyWith(
    bodyLarge: scaled.bodyLarge?.copyWith(height: 1.35),
    bodyMedium: scaled.bodyMedium?.copyWith(height: 1.35),
    bodySmall: scaled.bodySmall?.copyWith(height: 1.3),
    labelLarge: scaled.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: ZColors.greenDark,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontFamily: 'Tajawal', color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      labelStyle: const TextStyle(fontFamily: 'Tajawal', color: ZColors.grey, fontSize: 15),
      hintStyle: const TextStyle(fontFamily: 'Tajawal', color: ZColors.grey, fontSize: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD5E0DA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD5E0DA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ZColors.green, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ZColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 17, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ZColors.greenDark,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: ZColors.green, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: 'Tajawal', fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white),
    ),
  );
}

String two(int n) => n.toString().padLeft(2, '0');

String fmtMoney(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(2);
  final parts = s.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}${buf.toString()}.${parts[1]}';
}

String fmtDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

String nowIso() => DateTime.now().toIso8601String();

double parseAmount(String s) {
  final cleaned = s.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '').trim();
  return double.tryParse(cleaned) ?? 0;
}

class ZPanel extends StatelessWidget {
  const ZPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.radius = 18,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

class ZTileButton extends StatelessWidget {
  const ZTileButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(color: ZColors.greenSoft, shape: BoxShape.circle),
              child: Icon(icon, color: ZColors.green, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: ZColors.ink, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

class ZEmpty extends StatelessWidget {
  const ZEmpty({super.key, required this.text, this.icon = Icons.inbox_outlined});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 54, color: ZColors.grey.withValues(alpha: 0.6)),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: ZColors.grey, fontSize: 17)),
          ],
        ),
      ),
    );
  }
}

void zSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: error ? ZColors.red : ZColors.greenDark),
  );
}

Future<void> zAlert(BuildContext context, String title, String body) {
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً')),
      ],
    ),
  );
}

Future<bool> zConfirm(BuildContext context, String title, String body) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return r ?? false;
}

Future<void> showReceipt(
  BuildContext context, {
  required String title,
  required List<MapEntry<String, String>> rows,
  String? reference,
}) {
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.check_circle, color: ZColors.green, size: 28),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(r.key, style: const TextStyle(color: ZColors.grey, fontSize: 14.5)),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        r.value,
                        textAlign: TextAlign.left,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
            if (reference != null) ...[
              const Divider(),
              Text('الرقم المرجعي: $reference', style: const TextStyle(color: ZColors.grey, fontSize: 13.5)),
            ],
            const SizedBox(height: 6),
            const Text('بنك زايدة — لا عملية حقيقية', style: TextStyle(color: ZColors.grey, fontSize: 12.5)),
          ],
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تم')),
      ],
    ),
  );
}
