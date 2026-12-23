import fs from 'node:fs';

const F = 'lib/store.dart';
let s = fs.readFileSync(F, 'utf8');
const log = [];
function rep(from, to, label) {
  if (s.includes(to)) { log.push(label + ' :: already'); return; }
  if (!s.includes(from)) { log.push(label + ' :: MISSING'); return; }
  s = s.replace(from, to);
  log.push(label + ' :: ok');
}
rep('      last4: number.substring(12),', '      last4: number.substring(2),', 'card last4');
rep("        title: 'رصيد تجريبي ترحيبي (بانتظار الموافقة)',", "        title: 'رصيد ترحيبي (بانتظار الموافقة)',", 'welcome title');
rep('/// 16-digit account number stays as is; a phone number becomes 249XXXXXXXXX.', '/// 6-digit account number stays as is; a phone number becomes 249XXXXXXXXX.', 'doc comment');
fs.writeFileSync(F, s);
console.log(log.join('\n'));
