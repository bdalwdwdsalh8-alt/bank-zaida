import fs from 'node:fs';
import zlib from 'node:zlib';

const b64 = fs.readFileSync('tools/cards_v108_patch.b64', 'utf8').trim();
const patch = JSON.parse(zlib.gunzipSync(Buffer.from(b64, 'base64')).toString('utf8'));
for (const [file, ops] of Object.entries(patch)) {
  const lines = fs.readFileSync(file, 'utf8').split('\n');
  const sorted = [...ops].sort((a, b) => b[0] - a[0]);
  for (const [start, end, repl] of sorted) {
    lines.splice(start, end - start, ...repl);
  }
  fs.writeFileSync(file, lines.join('\n'));
  console.log('patched', file, ops.length, 'hunks');
}
console.log('done');
