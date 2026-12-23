import fs from 'node:fs';

function rep(file, a, b, label) {
  let s = fs.readFileSync(file, 'utf8');
  if (!s.includes(a)) { console.log('MISS', label); process.exitCode = 1; return; }
  s = s.replace(a, () => b);
  fs.writeFileSync(file, s);
  console.log('ok', label);
}

// 1) Splash: force LTR so the letters read z-a-i-d-a (not reversed under RTL), and bump the label
rep('lib/main.dart', `Row(
                    mainAxisSize: MainAxisSize.min,`, `Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                    mainAxisSize: MainAxisSize.min,`, 'splash row LTR open');
rep('lib/main.dart', `\n                    ],\n                  ),\n                  const SizedBox(height: 10),`, `\n                    ],\n                  ),\n                  ),\n                  const SizedBox(height: 10),`, 'splash row LTR close');
rep('lib/main.dart', `'v1.0.6'`, `'v1.0.7'`, 'splash version');

// 2) Home: remove the empty gold pill left over after removing the trial badge
rep('lib/screens/home.dart', ` Container(
 padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
 decoration: BoxDecoration(color: ZColors.gold, borderRadius: BorderRadius.circular(20)),
 child: const Text('', style: TextStyle(color: ZColors.greenDark, fontSize: 10, fontWeight: FontWeight.w800)),
 ),
`, ``, 'home empty gold pill');

// 3) Login screen: hints inside the box instead of floating labels overlapping the border/neighbouring field
rep('lib/screens/auth.dart', `labelText: 'أدخل رقم الحساب (6 أرقام) أو رقم الموبايل',`, `hintText: 'أدخل رقم الحساب (6 أرقام) أو رقم الموبايل',`, 'login account hint');
rep('lib/screens/auth.dart', `labelText: 'ادخل كلمة المرور',`, `hintText: 'أدخل كلمة المرور',`, 'login password hint');
