const fs = require('fs');
const path = require('path');
const dir = process.argv[2] || 'dist';
const BOM = Buffer.from([0xEF, 0xBB, 0xBF]);

for (const name of fs.readdirSync(dir)) {
  if (!name.toLowerCase().endsWith('.ps1')) continue;
  const p = path.join(dir, name);
  const buf = fs.readFileSync(p);
  const hasBom = buf[0] === 0xEF && buf[1] === 0xBB && buf[2] === 0xBF;
  if (hasBom) {
    console.log('BOM ok   ' + name);
    continue;
  }
  fs.writeFileSync(p, Buffer.concat([BOM, buf]));
  console.log('BOM added ' + name);
}
