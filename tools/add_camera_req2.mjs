import fs from 'node:fs';

const log = [];
const TITLE = 'إذن الكاميرا مطلوب';
const BODY = 'عشان نعمل التحقق من الوجه لازم تسمح للتطبيق يستعمل الكاميرا. من إعدادات التلفون ثم التطبيقات ثم زايدة ثم الصلاحيات ثم الكاميرا ثم السماح، وبعدها ارجع للتطبيق.';

{
  const P = 'pubspec.yaml';
  let s = fs.readFileSync(P, 'utf8');
  if (s.includes('permission_handler')) {
    log.push('pubspec :: already');
  } else {
    s = s.replace('  url_launcher: ^6.3.0', '  url_launcher: ^6.3.0\n  permission_handler: ^11.3.1');
    fs.writeFileSync(P, s);
    log.push('pubspec :: ' + (s.includes('permission_handler') ? 'ok' : 'MISSING'));
  }
}

{
  const F = 'lib/face_verify.dart';
  let s = fs.readFileSync(F, 'utf8');
  if (!s.includes('package:permission_handler/permission_handler.dart')) {
    s = s.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:permission_handler/permission_handler.dart';");
  }
  if (s.includes('Permission.camera.request')) {
    log.push('face_verify :: already');
  } else {
    const start = s.indexOf('class FaceVerificationScreen');
    const at = start < 0 ? -1 : s.indexOf('super.initState();', start);
    if (at < 0) {
      log.push('face_verify :: ANCHOR MISSING');
    } else {
      const lines = [
        'super.initState();',
        '    WidgetsBinding.instance.addPostFrameCallback((_) async {',
        '      final st = await Permission.camera.request();',
        '      if (!st.isGranted && mounted) {',
        '        await showDialog<void>(',
        '          context: context,',
        '          builder: (c) => AlertDialog(',
        '            title: const Text(' + JSON.stringify(TITLE) + '),',
        '            content: const Text(' + JSON.stringify(BODY) + '),',
        '            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text(\'حسناً\'))],',
        '          ),',
        '        );',
        '        if (mounted) Navigator.of(context).maybePop();',
        '      }',
        '    });',
      ];
      s = s.slice(0, at) + lines.join('\n') + s.slice(at + 'super.initState();'.length);
      fs.writeFileSync(F, s);
      log.push('face_verify :: ' + (s.includes('Permission.camera.request') ? 'ok' : 'MISSING'));
    }
  }
}

console.log(log.join('\n'));
