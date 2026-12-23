import fs from 'node:fs';

const log = [];

// 1) pubspec: add permission_handler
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

// 2) face_verify.dart: ask for the camera at runtime with a clear denial message
{
  const F = 'lib/face_verify.dart';
  let s = fs.readFileSync(F, 'utf8');
  if (!s.includes("package:permission_handler/permission_handler.dart")) {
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
      const hook = [
        'super.initState();',
        '    WidgetsBinding.instance.addPostFrameCallback((_) async {',
        '      final st = await Permission.camera.request();',
        '      if (!st.isGranted && mounted) {',
        '        await showDialog<void>(',
        '          context: context,',
        '          builder: (c) => AlertDialog(',
        "            title: const Text('طھط°ظ† ط§ظ„ظƒط§ظ…ظٹط±ط§ ط·ظ„ظˆط¨'),",
        '            content: const Text(',
        "              'ط¹ط´ط§ظ† ظ†ط¹ظ…ظ„ ط§ظ„طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ظˆط¬ظ‡ ظ„ط§ط²ظ… طھط³ظ…ط­ ظ„ظ„طھط·ط¨ظٹظ‚ ظٹط³طھط¹ظ…ظ„ ط§ظ„ظƒط§ظ…ظٹط±ط§. ظ…ظ† ط¥ط¹ط¯ط§ط¯ط§طھ ط§ظ„طھظ„ظپظˆظ† â†گ ط§ظ„طھط·ط¨ظٹظ‚ط§طھ â†گ ط²ط§ظٹط¯ط© â†گ ط§ظ„طµظ„ط§ط­ظٹط§طھ â†گ ط§ظ„ظƒط§ظ…ظٹط±ط§ â†گ ط§ظ„ط³ظ…ط§ط­طŒ ظˆط¨ط¹ط¯ظ‡ط§ ط±ط¬ط¹ ظ„ظ„طھط·ط¨ظٹظ‚.',",
        '            ),',
        "            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('ط­ط³ظ†ط§ظ‹'))],",
        '          ),',
        '        );',
        '        if (mounted) Navigator.of(context).maybePop();',
        '      }',
        '    });',
      ].join('\n');
      s = s.slice(0, at) + hook + s.slice(at + 'super.initState();'.length);
      fs.writeFileSync(F, s);
      log.push('face_verify :: ' + (s.includes('Permission.camera.request') ? 'ok' : 'MISSING'));
    }
  }
}

console.log(log.join('\n'));
