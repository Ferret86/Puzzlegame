// Generates the big late-game levels as solution grids (same format as WORLDS in index.html).
// Usage: node tools/gen_levels.js   -> prints two levels per world; paste them at the end of each world's list.
const WISH = { cat:['headOn','s'], hamster:['headOn','k'], bunny:['notNear','dachshund'], chick:['near','bunny'], fox:['headOn','k'], frog:['headOn','w'], owl:['avoid','s'], squirrel:['notNear','fox'],
  duck:['headOn','k'], turtle:['headOn','s'], fish:['avoid','s'], otter:['near','beaver'], penguin:['avoid','s'], lion:['headOn','s'], elephant:['headOn','w'], monkey:['near','panda'] };
const SMALL = new Set(['chick','hamster','hedgehog','frog','squirrel','fish','duck','penguin','monkey','bunny']);
const WORLDS = { pets:['cat','hamster','bunny','chick','dachshund','pig'], forest:['fox','frog','owl','squirrel','hedgehog','bear'], lake:['duck','turtle','fish','otter','beaver','frog'], zoo:['penguin','lion','elephant','monkey','panda'] };
const SHAPES = [ { cols:6, rows:7, holes:0 }, { cols:7, rows:7, holes:2 } ];
function rng(seed) { return () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const N4 = [[1,0],[-1,0],[0,1],[0,-1]];

function partition(R, cols, rows, holes) {
  const g = Array.from({length:rows}, () => Array(cols).fill(-1)), pieces = [];
  for (let i = 0; i < holes; ) { const x = R() < .5 ? 0 : cols-1, y = R() < .5 ? 0 : rows-1; if (g[y][x] === -1) { g[y][x] = -2; i++; } }
  for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) {
    if (g[y][x] !== -1) continue;
    const id = pieces.length, want = [2,3,3,4,4,4,5,5,6][Math.floor(R()*9)], cells = [[x,y]]; g[y][x] = id;
    while (cells.length < want) {
      const opt = []; for (const [cx,cy] of cells) for (const [a,b] of N4) { const nx = cx+a, ny = cy+b; if (nx >= 0 && ny >= 0 && nx < cols && ny < rows && g[ny][nx] === -1) opt.push([nx,ny]); }
      if (!opt.length) break;
      const c = opt[Math.floor(R()*opt.length)]; g[c[1]][c[0]] = id; cells.push(c);
    }
    if (cells.length < 2) return null;
    const w = Math.max(...cells.map(c=>c[0])) - Math.min(...cells.map(c=>c[0])) + 1, h = Math.max(...cells.map(c=>c[1])) - Math.min(...cells.map(c=>c[1])) + 1;
    if (Math.max(w, h) > 4) return null;                       // keep animals compact so they fit the tray
    pieces.push(cells);
  }
  return { g, pieces };
}
function make(R, world, shape) {
  for (let tries = 0; tries < 20000; tries++) {
    const P = partition(R, shape.cols, shape.rows, shape.holes); if (!P) continue;
    const { g, pieces } = P, list = WORLDS[world], used = Object.fromEntries(list.map(s => [s, 0]));
    if (pieces.length < 9 || pieces.length > 12) continue;
    const sp = pieces.map(cells => { const fit = list.filter(s => SMALL.has(s) === cells.length <= 3), pool = (fit.length ? fit : list).slice().sort((a,b) => used[a]-used[b] || R()-.5); used[pool[0]]++; return pool[0]; });
    if (list.some(s => !used[s]) || list.some(s => used[s] > 3)) continue;
    const adj = i => { const o = new Set(); for (const [x,y] of pieces[i]) for (const [a,b] of N4) { const v = (g[y+b]||[])[x+a]; if (v >= 0 && v !== i) o.add(sp[v]); } return o; };
    if (!pieces.every((_, i) => { const w = WISH[sp[i]]; return !w || (w[0] === 'near' ? adj(i).has(w[1]) : w[0] === 'notNear' ? !adj(i).has(w[1]) : true); })) continue;
    // heads: the cell with the fewest neighbours inside the animal (an end), tiles under the heads that wish for one
    const tiles = Array.from({length:shape.rows}, () => Array(shape.cols).fill('.'));
    const heads = pieces.map((cells, i) => { const ends = cells.map(c => [c, cells.filter(d => Math.abs(d[0]-c[0]) + Math.abs(d[1]-c[1]) === 1).length]).sort((a,b) => a[1]-b[1] || R()-.5); return ends[0][0]; });
    pieces.forEach((_, i) => { const w = WISH[sp[i]]; if (w && w[0] === 'headOn') tiles[heads[i][1]][heads[i][0]] = w[1]; });
    // a few decoy tiles; never a sun spot under an animal that avoids the sun
    const kinds = [...new Set(list.map(s => WISH[s]).filter(w => w && (w[0] === 'headOn' || w[0] === 'avoid')).map(w => w[1]))];
    for (let n = 0, guard = 0; n < 3 && guard < 200; guard++) {
      const x = Math.floor(R()*shape.cols), y = Math.floor(R()*shape.rows), k = kinds[Math.floor(R()*kinds.length)], id = g[y][x];
      if (id < 0 || tiles[y][x] !== '.') continue; const w = WISH[sp[id]];
      if (k === 's' && w && w[0] === 'avoid') continue;
      tiles[y][x] = k; n++;
    }
    const L = 'abcdefghijklmnopqrstuvwxyz';
    const grid = g.map((row, y) => row.map((v, x) => v < 0 ? '#' : heads[v][0] === x && heads[v][1] === y ? L[v].toUpperCase() : L[v]).join(''));
    return `    { grid:[${grid.map(r => `'${r}'`).join(',')}], map:{${sp.map((s, i) => `${L[i]}:'${s}'`).join(',')}}, tiles:[${tiles.map(r => `'${r.join('')}'`).join(',')}] },`;
  }
  throw new Error('no level for ' + world);
}
Object.keys(WORLDS).forEach((w, wi) => { console.log('// ' + w); SHAPES.forEach((s, si) => console.log(make(rng(1000 + wi*10 + si), w, s))); });
