// One-shot hotfix applier (idempotent). Run via workflow_dispatch.
import fs from 'node:fs';

let changed = false;

// 1) auth.dart: need dart:async for Timer
{
  const p = 'lib/screens/auth.dart';
  let s = fs.readFileSync(p, 'utf8');
  if (!s.includes("import 'dart:async';")) {
    s = s.replace("import 'dart:convert';", "import 'dart:async';\nimport 'dart:convert';");
    fs.writeFileSync(p, s);
    changed = true;
  }
}

// 2) features.dart: remove invalid TextField param
{
  const p = 'lib/screens/features.dart';
  let s = fs.readFileSync(p, 'utf8');
  const bad = "                  TextField(controller: TextEditingController(), enabled: false, decoration: const InputDecoration(labelText: 'قريباً — استخدم التحويلات حالياً'), visible: false),";
  const good = "                  const Text('الدفع برمز المتجر قريباً — استخدم «تحويلات» حالياً.', style: TextStyle(color: ZColors.grey, fontSize: 12)),";
  if (s.includes(bad)) {
    s = s.replace(bad, good);
    fs.writeFileSync(p, s);
    changed = true;
  }
}

// 3) unused imports
{
  const p = 'lib/screens/common.dart';
  let s = fs.readFileSync(p, 'utf8');
  if (s.includes("import '../main.dart';\n")) {
    s = s.replace("import '../main.dart';\n", '');
    fs.writeFileSync(p, s);
    changed = true;
  }
}
{
  const p = 'lib/screens/home.dart';
  let s = fs.readFileSync(p, 'utf8');
  if (s.includes("import '../store.dart';\n")) {
    s = s.replace("import '../store.dart';\n", '');
    fs.writeFileSync(p, s);
    changed = true;
  }
}

// 4) store.dart: server credit delta handles top-ups (+) and withdrawals from Zaida (-)
{
  const p = 'lib/store.dart';
  let s = fs.readFileSync(p, 'utf8');
  const start = s.indexOf('  void _applyTopup(BankAccount acc, double total) {');
  const end = s.indexOf('  Future<void> markBotSent', start);
  if (start >= 0 && end > start && s.includes('شحن رصيد من الإدارة')) {
    const fn = [
      '  void _applyTopup(BankAccount acc, double total) {',
      '    final delta = total - acc.topupApplied;',
      '    if (delta.abs() < 0.005) return;',
      '    acc.topupApplied = total;',
      '    acc.balance += delta;',
      '    final pos = delta > 0;',
      '    txns.insert(',
      '      0,',
      '      Txn(',
      '        id: _newId(),',
      '        account: acc.number,',
      "        type: pos ? 'topup' : 'withdraw_to_zaida',",
      "        title: pos ? 'شحن رصيد من الإدارة' : 'سحب إلى زائدة',",
      '        amount: delta,',
      '        date: DateTime.now().toIso8601String(),',
      "        reference: pos ? 'TOPUP' : 'ZAIDA_OUT',",
      '      ),',
      '    );',
      '  }',
      '',
      '',
    ].join('\n');
    s = s.slice(0, start) + fn + s.slice(end);
    fs.writeFileSync(p, s);
    changed = true;
  }
}

console.log(changed ? 'hotfix applied' : 'nothing to change');
