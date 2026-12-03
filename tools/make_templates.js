// Rendert für jede Form eine flache Vorlage (Silhouette + Gesichtsmarke) als 1024x1024-PNG.
// Aufruf: node tools/make_templates.js shapes.json art/templates
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const list = JSON.parse(fs.readFileSync(process.argv[2])), out = process.argv[3];
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1024, height: 1024 } });
  await p.goto('file://' + __dirname + '/../prototype/index.html');
  await p.waitForTimeout(400);
  for (const it of list) {
    await p.evaluate(({ sp, cells }) => {
      const w = Math.max(...cells.map(c => c[0])) + 1, h = Math.max(...cells.map(c => c[1])) + 1;
      const u = Math.floor(1024 / (Math.max(w, h) + 0.5));
      let body = pieceSVG(sp, cells, 'happy');
      body = body.slice(0, body.lastIndexOf('<g pointer-events="none">'));      // nur der Körper
      const hx = cells[0][0] * 100 + 50, hy = cells[0][1] * 100 + 50;
      const face = `<g transform="translate(${hx} ${hy})" fill="none" stroke="#2f2630" stroke-width="4" stroke-linecap="round">
        <path d="M-24 0 q7 8 14 0 M10 0 q7 8 14 0 M-5 16 q5 5 10 0"/>
        <ellipse cx="-29" cy="15" rx="7" ry="4.5" fill="#ff8fa3" stroke="none"/><ellipse cx="29" cy="15" rx="7" ry="4.5" fill="#ff8fa3" stroke="none"/></g>`;
      document.body.innerHTML = `<div style="position:fixed;inset:0;background:#fff;display:flex;align-items:center;justify-content:center"><svg width="${w * u}" height="${h * u}" viewBox="0 0 ${w * 100} ${h * 100}">${body}${face}</svg></div>`;
    }, it);
    await p.screenshot({ path: `${out}/${it.name}.png` });
  }
  await b.close();
})();
