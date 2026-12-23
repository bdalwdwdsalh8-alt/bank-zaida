import fs from 'node:fs';

const F = 'android/app/src/main/AndroidManifest.xml';
let s = fs.readFileSync(F, 'utf8');
if (s.includes('android.permission.CAMERA')) {
  console.log('camera permission already there');
} else {
  const tag = '<uses-permission android:name="android.permission.CAMERA"/>';
  s = s.replace('<application', tag + '\n    <application');
  fs.writeFileSync(F, s);
  console.log('camera permission added');
}
