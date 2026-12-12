// Tải mô hình CC0 từ Poly Haven (bản 1k glTF) vào assets/models/<id>/. Dùng: node tools/fetch_polyhaven.js id1 id2 ...
const fs = require('fs');
const path = require('path');
async function get(url, dest) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(url + ' ' + r.status);
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  fs.writeFileSync(dest, Buffer.from(await r.arrayBuffer()));
}
(async () => {
  for (const id of process.argv.slice(2)) {
    const j = await (await fetch('https://api.polyhaven.com/files/' + id)).json();
    const g = j.gltf['1k'].gltf;
    const dir = path.join('assets', 'models', id);
    await get(g.url, path.join(dir, path.basename(g.url)));
    for (const [p, f] of Object.entries(g.include || {})) await get(f.url, path.join(dir, p));
    console.log('ok', id);
  }
})();
