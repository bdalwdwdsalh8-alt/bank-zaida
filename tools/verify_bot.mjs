// Calls the live Halagi bot worker endpoints for بنك زايدة and prints the results.
const BASE = 'https://halagi-admin-bot.bdalwdwdsalh8.workers.dev';
const PIN = process.env.ZAIDA_PIN || 'zaida-admin-2026';
const ACC = '2491999999990001';
const IMG =
  'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AVN//2Q==';

async function post(path, body) {
  try {
    const r = await fetch(BASE + path, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    const t = await r.text();
    return { status: r.status, text: t.slice(0, 700) };
  } catch (e) {
    return { error: String(e) };
  }
}
async function get(path) {
  try {
    const r = await fetch(BASE + path);
    const t = await r.text();
    return { status: r.status, text: t.slice(0, 300) };
  } catch (e) {
    return { error: String(e) };
  }
}

const out = {};
out.adminPage = (await get('/api/zaida-admin')).status;
out.register = await post('/api/zaida-register', {
  app: 'bank-zaida',
  account: ACC,
  name: 'اختبار بنك زايدة',
  phone: '249900000000',
  email: 'test@zaida.test',
  dob: '2000-01-01',
  gender: 'ذكر',
  idType: 'جواز سفر',
  idNumber: 'TEST-1',
  faceId: 'FID-TEST0001',
  liveness: 91,
  facePhoto: IMG,
  idPhoto: IMG,
});
out.status1 = await get('/api/zaida-status?account=' + ACC);
out.list = (await post('/api/zaida-admin/list', { pin: PIN, q: '' })).text;
out.approve = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'approve' });
out.topup = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'topup', amount: 1000 });
out.freeze = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'freeze' });
out.unfreeze = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'unfreeze' });
out.ban = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'ban' });
out.unban = await post('/api/zaida-admin/action', { pin: PIN, account: ACC, action: 'unban' });
out.sync = await post('/api/zaida-sync', { account: ACC, balance: 25000 });
out.lookup = await post('/api/zaida-bank-lookup', { account: ACC });
out.deposit = await post('/api/zaida-bank-deposit', { account: ACC, amount: 500, ref: 'TEST-SITE-1' });
out.wdTooMuch = await post('/api/zaida-bank-withdraw', { account: ACC, amount: 9999999, ref: 'T' });
out.withdraw = await post('/api/zaida-bank-withdraw', { account: ACC, amount: 100, ref: 'TEST-SITE-2' });
out.statusFinal = await get('/api/zaida-status?account=' + ACC);
out.badPin = (await post('/api/zaida-admin/list', { pin: 'wrong', q: '' })).status;
console.log(JSON.stringify(out, null, 2));
