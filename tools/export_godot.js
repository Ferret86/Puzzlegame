// One-time migration helper: renders the art of the HTML prototype (index.html) to PNG parts and dumps its data
// as JSON for the Godot project in godot/. After the move, godot/data/*.json is the source of truth.
// Usage: node tools/export_godot.js      (needs playwright)
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..'), OUT = path.join(ROOT, 'godot');
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport:{ width:1400, height:1400 }, deviceScaleFactor:1 });
  await p.goto('file://' + ROOT + '/index.html', { waitUntil:'load' }); await p.waitForTimeout(800);
  await p.evaluate(() => {
    document.documentElement.style.background = 'transparent'; document.body.className = ''; document.body.style.cssText = 'background:none;margin:0';
    document.body.innerHTML = WATERDEFS + '<style>*{animation:none!important} #x svg{display:block;width:100%;overflow:visible}</style><div id="x" style="position:fixed;left:0;top:0;box-sizing:border-box"></div>';
  });
  const shot = async (file, html, w, pad = 0) => {
    await p.evaluate(([html, w, pad]) => { const x = document.getElementById('x'); x.style.width = (w + 2*pad) + 'px'; x.style.padding = pad + 'px'; x.innerHTML = html; }, [html, w, pad]);
    await p.waitForTimeout(60);
    await (await p.$('#x')).screenshot({ path: path.join(OUT, file), omitBackground:true });
  };
  // ---- data
  const data = await p.evaluate(() => ({ worlds:WORLDS, species:SPECIES, strings:STRINGS, letters:LETTERS, scenes:SCENES, tileBg:TILE_BG, tileEdge:TILE_EDGE }));
  // ---- animal parts (150x150 units around the cell centre, rendered at 3x)
  const box = s => `<svg viewBox="-75 -75 150 150">${s}</svg>`;
  for (const sp of Object.keys(data.species)) {
    const parts = await p.evaluate(sp => { const S = SPECIES[sp];
      const fp = sp === 'hedgehog' || sp === 'fish' ? '' : mir(`<ellipse cx="-14" cy="36.5" rx="8.5" ry="6" fill="${S.paw||S.light}" stroke="${S.line}" stroke-width="3.2"/>`);
      const deco = sp === 'hedgehog' ? SPIKES.map(([x,y],k)=>`<path d="M${x-4} ${y+4} l4 -9 l4 9" fill="none" stroke="${k%2?'#b89069':'#6a4830'}" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>`).join('') : DECO[sp] && sp !== 'panda' ? DECO[sp](S) : '';
      return { awake:FACE[sp](S,'awake') + fp, happy:FACE[sp](S,'happy') + fp, grumpy:FACE[sp](S,'grumpy') + fp, deco, tail:TAIL[sp] ? TAIL[sp](S) : '' }; }, sp);
    for (const m of ['awake','happy','grumpy']) await shot(`art/animals/${sp}_face_${m}.png`, box(parts[m]), 450);
    if (parts.deco) await shot(`art/animals/${sp}_deco.png`, box(parts.deco), 450);
    if (parts.tail) await shot(`art/animals/${sp}_tail.png`, box(parts.tail), 450);
    data.species[sp].deco = !!parts.deco; data.species[sp].tail = !!parts.tail;
  }
  // ---- tiles
  for (const t of ['s','w','k']) await shot(`art/tiles/${t}.png`, `<svg viewBox="-50 -50 100 100">${await p.evaluate(t => tileIcon(t), t)}</svg>`, 300);
  await shot('art/tiles/bush.png', `<svg viewBox="0 0 100 100"><rect width="100" height="100" fill="#8fcf78"/><g transform="translate(50 54)"><circle cx="-18" cy="6" r="22" fill="#4f9d4a"/><circle cx="18" cy="8" r="20" fill="#4f9d4a"/><circle cx="0" cy="-10" r="26" fill="#5fae57"/><circle cx="-8" cy="-14" r="5" fill="#ffd1e1"/><circle cx="14" cy="2" r="5" fill="#fff3a8"/><circle cx="-20" cy="10" r="4" fill="#fff"/></g></svg>`, 300);
  // ---- scenery: every decoration once, at 2.5x its on-screen width, with 15% padding for shadows
  const K = 2.5, PAD = .15, seen = {};
  for (const [key, S] of Object.entries(data.scenes)) {
    S.deco = await Promise.all(S.deco.map(async ([a, arg, x, y, w, cls, r]) => {
      const name = (a === 'img' ? arg.replace('/', '_') : a + (arg === '' || arg === undefined ? '' : '_' + String(arg).replace('#', ''))), big = seen[name] || 0;
      return { name, a, arg, x, y, w, cls:cls || '', r:r || 0, tex: a === 'img' ? `res://art/${arg}.webp` : `res://art/scenery/${name}.png`, pad: a === 'img' ? 0 : PAD };
    }));
    for (const d of S.deco) if (d.a !== 'img' && (seen[d.name] || 0) < d.w) {
      seen[d.name] = d.w; const html = await p.evaluate(([a, arg]) => ART[a](arg), [d.a, d.arg]);
      await shot(`art/scenery/${d.name}.png`, html, Math.round(d.w * K), Math.round(d.w * K * PAD));
    }
    S.deco.forEach(d => { delete d.a; delete d.arg; });
    S.fly = []; S.paths = S.paths.map(([kind, d]) => ({ kind, d }));
  }
  data.sceneryPad = PAD;
  // ---- ground tiles
  await shot('art/ground/planks.png', `<svg viewBox="0 0 264 100"><defs>${await p.evaluate(() => FLOOR.match(/<pattern[\s\S]*<\/pattern>/)[0])}</defs><rect width="264" height="100" fill="url(#planks)"/></svg>`, 528);
  for (const key of ['forest','zoo']) { const g = data.scenes[key].grass;
    await shot(`art/ground/tufts_${key}.png`, `<svg viewBox="0 0 236 208"><defs>${await p.evaluate(g => GRASS(...g).match(/<pattern[\s\S]*<\/pattern>/)[0], g)}</defs><rect width="236" height="208" fill="url(#tuft)"/></svg>`, 472); }
  for (const f of ['strings','species','worlds','scenes']) fs.writeFileSync(path.join(OUT, 'data', f + '.json'), JSON.stringify(f === 'worlds' ? { letters:data.letters, tileBg:data.tileBg, tileEdge:data.tileEdge, worlds:data.worlds } : f === 'scenes' ? { pad:PAD, scenes:data.scenes } : data[f], null, f === 'worlds' ? 0 : 1));
  await b.close();
})();
