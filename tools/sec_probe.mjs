// Safe live probe of the Zaida Bank worker (no state-changing calls on real accounts).
const BASE = process.env.ZAIDA_BANK_BASE || 'https://halagi-admin-bot.bdalwdwdsalh8.workers.dev';
const redact = (j) => {
  if (!j || typeof j !== 'object') return j;
  const o = { ...j };
  if (typeof o.name === 'string' && o.name.length) o.name = '[name len=' + o.name.length + ']';
  return o;
};
const clip = (t) => String(t || '').replace(/\s+/g, ' ').slice(0, 400);
async function probe(name, method, path, body, expectAfterFix) {
  let status = 0, text = '';
  try {
    const r = await fetch(BASE + path, {
      method,
      headers: { ...(body ? { 'content-type': 'application/json' } : {}), 'user-agent': 'zaida-bank-sec-check/1' },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
    status = r.status;
    text = await r.text();
    let j = null;
    try { j = JSON.parse(text); } catch (e) {}
    text = j ? JSON.stringify(redact(j)) : clip(text);
  } catch (e) {
    text = 'ERR ' + (e && e.message);
  }
  const got = status + ' ' + clip(text);
  console.log('\n[' + name + '] ' + method + ' ' + path + (body ? ' ' + JSON.stringify(body) : ''));
  console.log('  got: ' + got);
  console.log('  after-fix expects: ' + expectAfterFix);
}
await probe('health', 'GET', '/health', null, '200');
await probe('status-no-password', 'GET', '/api/zaida-status?account=242580', null, '200 WITHOUT balance/topupTotal (only status/name/frozen)');
await probe('sync-no-password', 'POST', '/api/zaida-sync', { account: '242580' }, '401 missing_password_hash (hole if 200 with balance)');
await probe('sync-balance-no-password-nonexistent', 'POST', '/api/zaida-sync', { account: '999998', balance: 5000000 }, '404 not_found');
await probe('transfer-oversized', 'POST', '/api/zaida-transfer', { from: '242580', to: '820544', amount: 1000000000000, passwordHash: '0'.repeat(64) }, '400 amount_too_large (or 401 wrong_password before deploy)');
await probe('register-bad-input', 'POST', '/api/zaida-register', { account: '12', name: 'x' }, '400 invalid_account');
await probe('admin-wrong-pin', 'POST', '/api/zaida-admin/list', { pin: '000000' }, '401 bad_pin or 503 pin_not_configured');
await probe('admin-page', 'GET', '/api/zaida-admin', null, '200 html (no secret in page)');
await probe('wallet-lookup-unknown', 'GET', '/api/zaida-wallet-lookup?walletNo=42000000', null, '404 not_found');
console.log('\nDONE');
