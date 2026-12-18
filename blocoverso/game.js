(() => {
'use strict';

// ---------------------------------------------------------------- constantes
const CS = 16, CH = 64, SEA = 22;
const AIR = 0, GRASS = 1, DIRT = 2, STONE = 3, SAND = 4, LOG = 5, LEAVES = 6,
      PLANKS = 7, WATER = 8, BRICK = 9, SNOW = 10, GLASS = 11;

// tiles do atlas: 0 grama-topo 1 grama-lado 2 terra 3 pedra 4 areia 5 tronco-lado
// 6 tronco-topo 7 folhas 8 tabuas 9 agua 10 tijolo 11 neve-topo 12 neve-lado 13 vidro
// tiles: [topo, base, lado]
const BLOCKS = {
  [GRASS]:  { name: 'Grama',   tiles: [0, 2, 1] },
  [DIRT]:   { name: 'Terra',   tiles: [2, 2, 2] },
  [STONE]:  { name: 'Pedra',   tiles: [3, 3, 3] },
  [SAND]:   { name: 'Areia',   tiles: [4, 4, 4] },
  [LOG]:    { name: 'Tronco',  tiles: [6, 6, 5] },
  [LEAVES]: { name: 'Folhas',  tiles: [7, 7, 7] },
  [PLANKS]: { name: 'Tábuas',  tiles: [8, 8, 8] },
  [WATER]:  { name: 'Água',    tiles: [9, 9, 9] },
  [BRICK]:  { name: 'Tijolo',  tiles: [10, 10, 10] },
  [SNOW]:   { name: 'Neve',    tiles: [11, 2, 12] },
  [GLASS]:  { name: 'Vidro',   tiles: [13, 13, 13] },
};
const HOTBAR = [GRASS, DIRT, STONE, SAND, LOG, PLANKS, BRICK, GLASS, LEAVES];
const isOpaque = id => id !== AIR && id !== WATER && id !== GLASS;
const isSolid = id => id !== AIR && id !== WATER;

// ---------------------------------------------------------------- estado salvo
const SAVE_KEY = 'blocoverso-v1';
let save = null;
try { save = JSON.parse(localStorage.getItem(SAVE_KEY) || 'null'); } catch (e) { save = null; }
let SEED = (save && save.seed) || (Math.random() * 1e9 | 0);
let edits = (save && save.edits) || {};
let saveDirty = false;

// ---------------------------------------------------------------- ruido
function hash2(x, y) {
  let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(SEED, 1442695041)) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
function vnoise(x, y) {
  const xi = Math.floor(x), yi = Math.floor(y);
  let fx = x - xi, fy = y - yi;
  fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
  const a = hash2(xi, yi), b = hash2(xi + 1, yi), c = hash2(xi, yi + 1), d = hash2(xi + 1, yi + 1);
  return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
}
function fbm(x, y, oct) {
  let s = 0, amp = 1, norm = 0, f = 1;
  for (let i = 0; i < oct; i++) {
    s += (vnoise(x * f, y * f) * 2 - 1) * amp; norm += amp; amp *= 0.5; f *= 2;
  }
  return s / norm;
}
function heightAt(x, z) {
  const c = fbm(x / 150, z / 150, 3);
  let h = 28 + c * 16;
  h += fbm(x / 45 + 100, z / 45 + 100, 4) * 7;
  const m = Math.max(0, fbm(x / 90 + 500, z / 90 + 500, 3) - 0.12);
  h += m * 62;
  return Math.max(3, Math.min(CH - 4, Math.floor(h)));
}
function treeAt(x, z) { return hash2(x * 7 + 13, z * 7 + 91) < 0.0085; }
function surfaceBlock(h) {
  if (h <= SEA + 1) return SAND;
  if (h >= 50) return SNOW;
  if (h >= 40) return STONE;
  return GRASS;
}

// ---------------------------------------------------------------- atlas de texturas (pixel art gerada)
const TILE = 16, ACOLS = 8, AROWS = 2;
const atlas = document.createElement('canvas');
atlas.width = TILE * ACOLS; atlas.height = TILE * AROWS;
const actx = atlas.getContext('2d');
const tileColors = [];
function mulberry(a) { return () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function paint(tile, fn) {
  const rnd = mulberry(tile * 977 + 5);
  const img = actx.createImageData(TILE, TILE);
  let sr = 0, sg = 0, sb = 0, n = 0;
  for (let y = 0; y < TILE; y++) for (let x = 0; x < TILE; x++) {
    const c = fn(x, y, rnd);
    const o = (y * TILE + x) * 4;
    img.data[o] = c[0]; img.data[o + 1] = c[1]; img.data[o + 2] = c[2]; img.data[o + 3] = c[3] === undefined ? 255 : c[3];
    sr += c[0]; sg += c[1]; sb += c[2]; n++;
  }
  actx.putImageData(img, (tile % ACOLS) * TILE, Math.floor(tile / ACOLS) * TILE);
  tileColors[tile] = [sr / n | 0, sg / n | 0, sb / n | 0];
}
const jit = (c, r, k) => { const d = (r() - 0.5) * 2 * k; return [c[0] + d, c[1] + d, c[2] + d]; };
const sh = (c, k) => [c[0] * k, c[1] * k, c[2] * k];
(function buildAtlas() {
  const grassTop = (x, y, r) => { const c = jit([88, 160, 58], r, 18); return r() < 0.08 ? sh(c, 0.78) : c; };
  paint(0, grassTop);
  const dirt = (x, y, r) => { const c = jit([134, 96, 67], r, 14); return r() < 0.06 ? sh(c, 0.7) : (r() < 0.04 ? sh(c, 1.2) : c); };
  paint(2, dirt);
  paint(1, (x, y, r) => {
    const edge = 3 + (hash2(x * 3 + 1, 77) < 0.5 ? 1 : 0) + (hash2(x * 5 + 9, 31) < 0.25 ? 1 : 0);
    return y < edge ? grassTop(x, y, r) : dirt(x, y, r);
  });
  paint(3, (x, y, r) => {
    const c = jit([126, 126, 132], r, 12);
    const blob = Math.sin(x * 1.7 + y * 0.9) + Math.cos(y * 1.9 - x * 0.6);
    return blob > 1.1 ? sh(c, 0.82) : (blob < -1.2 ? sh(c, 1.12) : c);
  });
  paint(4, (x, y, r) => jit([220, 205, 148], r, 9));
  paint(5, (x, y, r) => {
    const col = 0.82 + hash2(x, 5) * 0.3;
    return sh(jit([104, 78, 48], r, 8), col);
  });
  paint(6, (x, y, r) => {
    const d = Math.max(Math.abs(x - 7.5), Math.abs(y - 7.5));
    if (d > 6.5) return jit([88, 64, 38], r, 8);
    return jit(Math.floor(d) % 2 ? [168, 132, 82] : [140, 106, 62], r, 8);
  });
  paint(7, (x, y, r) => {
    const v = r();
    const c = jit([50, 122, 46], r, 20);
    return v < 0.14 ? sh(c, 0.55) : (v > 0.9 ? sh(c, 1.35) : c);
  });
  paint(8, (x, y, r) => {
    const row = y >> 2;
    if (y % 4 === 3) return [112, 80, 44];
    const c = jit(row % 2 ? [182, 142, 86] : [170, 130, 78], r, 7);
    return ((x + row * 5) % 16 === 0) ? sh(c, 0.7) : c;
  });
  paint(9, (x, y, r) => {
    const s = Math.sin(x * 0.9 + y * 0.5) * 0.5 + Math.cos(y * 1.1 - x * 0.3) * 0.5;
    return [48 + s * 12, 112 + s * 16, 205 + s * 14, 175];
  });
  paint(10, (x, y, r) => {
    const row = y >> 2, off = (row % 2) * 4;
    if (y % 4 === 3 || (x + off) % 8 === 7) return jit([196, 192, 184], r, 6);
    return jit([158, 66, 52], r, 14);
  });
  paint(11, (x, y, r) => jit([241, 246, 251], r, 6));
  paint(12, (x, y, r) => {
    const edge = 4 + (hash2(x * 3 + 4, 12) < 0.5 ? 1 : 0);
    return y < edge ? jit([241, 246, 251], r, 6) : dirt(x, y, r);
  });
  paint(13, (x, y, r) => {
    const e = x === 0 || y === 0 || x === 15 || y === 15;
    if (e) return [200, 230, 245, 230];
    if ((x === y && x > 2 && x < 7) || (x === y + 1 && x > 3 && x < 7)) return [255, 255, 255, 170];
    return [190, 225, 245, 38];
  });
})();
const atlasTex = new THREE.CanvasTexture(atlas);
atlasTex.magFilter = THREE.NearestFilter;
atlasTex.minFilter = THREE.NearestFilter;
atlasTex.generateMipmaps = false;

// ---------------------------------------------------------------- three.js
const canvas = document.getElementById('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(72, 1, 0.08, 520);
camera.rotation.order = 'YXZ';
scene.add(camera);
function resize() {
  renderer.setSize(window.innerWidth, window.innerHeight, false);
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
}
window.addEventListener('resize', resize); resize();

const ambient = new THREE.AmbientLight(0xffffff, 0.6);
const sunLight = new THREE.DirectionalLight(0xffffff, 0.7);
scene.add(ambient, sunLight);
scene.fog = new THREE.Fog(0x87c5ff, 40, 90);
scene.background = new THREE.Color(0x87c5ff);

const matOpaque = new THREE.MeshLambertMaterial({ map: atlasTex, vertexColors: true });
const matTrans = new THREE.MeshLambertMaterial({ map: atlasTex, vertexColors: true, transparent: true, depthWrite: false });

// ceu: sol, lua, estrelas
const sky = new THREE.Group(); scene.add(sky);
function skyPlane(color, size) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(size, size),
    new THREE.MeshBasicMaterial({ color, fog: false, depthWrite: false }));
  m.renderOrder = -10; sky.add(m); return m;
}
const sunMesh = skyPlane(0xfff1a8, 46), moonMesh = skyPlane(0xdfe6ff, 30);
const starGeo = new THREE.BufferGeometry();
{
  const p = new Float32Array(500 * 3);
  for (let i = 0; i < 500; i++) {
    const u = Math.random() * 2 - 1, a = Math.random() * Math.PI * 2, r = Math.sqrt(1 - u * u);
    p[i * 3] = Math.cos(a) * r * 400; p[i * 3 + 1] = u * 400; p[i * 3 + 2] = Math.sin(a) * r * 400;
  }
  starGeo.setAttribute('position', new THREE.BufferAttribute(p, 3));
}
const starMat = new THREE.PointsMaterial({ color: 0xffffff, size: 2, sizeAttenuation: false, fog: false, transparent: true, opacity: 0, depthWrite: false });
const stars = new THREE.Points(starGeo, starMat); stars.renderOrder = -9; sky.add(stars);

// destaque do bloco mirado
const hl = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(1.004, 1.004, 1.004)),
  new THREE.LineBasicMaterial({ color: 0x000000 }));
hl.visible = false; scene.add(hl);

// ---------------------------------------------------------------- mundo
const chunks = new Map();
let RD = 6;
const key = (cx, cz) => cx + ',' + cz;
const cidx = (x, y, z) => (y * CS + z) * CS + x;

function genChunk(cx, cz) {
  const data = new Uint8Array(CS * CH * CS);
  const bx = cx * CS, bz = cz * CS;
  let maxY = 0;
  for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    const h = heightAt(bx + x, bz + z);
    const top = surfaceBlock(h);
    for (let y = 0; y <= h; y++) {
      let id = STONE;
      if (y === h) id = top;
      else if (y >= h - 3) id = (top === SAND) ? SAND : (top === GRASS ? DIRT : (top === SNOW ? STONE : STONE));
      data[cidx(x, y, z)] = id;
    }
    for (let y = h + 1; y <= SEA; y++) data[cidx(x, y, z)] = WATER;
    maxY = Math.max(maxY, h, h < SEA ? SEA : 0);
  }
  // arvores (deterministicas, atravessam bordas de chunk)
  for (let tz = bz - 2; tz < bz + CS + 2; tz++) for (let tx = bx - 2; tx < bx + CS + 2; tx++) {
    if (!treeAt(tx, tz)) continue;
    const gh = heightAt(tx, tz);
    if (surfaceBlock(gh) !== GRASS) continue;
    const th = 4 + Math.floor(hash2(tx, tz + 5) * 2);
    const set = (x, y, z, id, force) => {
      const lx = x - bx, lz = z - bz;
      if (lx < 0 || lx >= CS || lz < 0 || lz >= CS || y >= CH) return;
      const i = cidx(lx, y, lz);
      if (force || data[i] === AIR) { data[i] = id; if (y > maxY) maxY = y; }
    };
    for (let y = gh + 1; y <= gh + th; y++) set(tx, y, tz, LOG, true);
    for (let ly = gh + th - 2; ly <= gh + th + 1; ly++) {
      const r = ly >= gh + th ? 1 : 2;
      for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) {
        if (Math.abs(dx) === r && Math.abs(dz) === r && (r === 2 || ly === gh + th + 1) && hash2(tx + dx * 31, tz + dz * 17 + ly) < 0.6) continue;
        if (dx === 0 && dz === 0 && ly <= gh + th) continue;
        set(tx + dx, ly, tz + dz, LEAVES, false);
      }
    }
  }
  // edicoes do jogador
  const e = edits[key(cx, cz)];
  if (e) for (const k in e) { const i = +k; data[i] = e[k]; const y = Math.floor(i / (CS * CS)); if (e[k] && y > maxY) maxY = y; }
  const ch = { cx, cz, data, maxY, mesh: null, tmesh: null, meshed: false };
  chunks.set(key(cx, cz), ch);
  return ch;
}

function getBlock(x, y, z) {
  if (y < 0) return STONE;
  if (y >= CH) return AIR;
  const ch = chunks.get(key(x >> 4, z >> 4));
  if (!ch) return AIR;
  return ch.data[cidx(x & 15, y, z & 15)];
}
function solidAt(x, y, z) {
  if (y < 0) return true;
  if (y >= CH) return false;
  const ch = chunks.get(key(x >> 4, z >> 4));
  if (!ch) return true; // chunk ainda nao existe: parede invisivel
  return isSolid(ch.data[cidx(x & 15, y, z & 15)]);
}

// faces: normal, slot do tile (0 topo, 1 base, 2 lado), sombreado, vertices [x,y,z,u,v]
const FACES = [
  { n: [-1, 0, 0], slot: 2, sh: 0.86, c: [[0, 1, 0, 0, 1], [0, 0, 0, 0, 0], [0, 1, 1, 1, 1], [0, 0, 1, 1, 0]] },
  { n: [1, 0, 0],  slot: 2, sh: 0.86, c: [[1, 1, 1, 0, 1], [1, 0, 1, 0, 0], [1, 1, 0, 1, 1], [1, 0, 0, 1, 0]] },
  { n: [0, -1, 0], slot: 1, sh: 0.6,  c: [[1, 0, 1, 1, 0], [0, 0, 1, 0, 0], [1, 0, 0, 1, 1], [0, 0, 0, 0, 1]] },
  { n: [0, 1, 0],  slot: 0, sh: 1.0,  c: [[0, 1, 1, 1, 1], [1, 1, 1, 0, 1], [0, 1, 0, 1, 0], [1, 1, 0, 0, 0]] },
  { n: [0, 0, -1], slot: 2, sh: 0.76, c: [[1, 0, 0, 0, 0], [0, 0, 0, 1, 0], [1, 1, 0, 0, 1], [0, 1, 0, 1, 1]] },
  { n: [0, 0, 1],  slot: 2, sh: 0.76, c: [[0, 0, 1, 0, 0], [1, 0, 1, 1, 0], [0, 1, 1, 0, 1], [1, 1, 1, 1, 1]] },
];
// deslocamentos de oclusao ambiente por vertice
for (const f of FACES) {
  f.ao = f.c.map(v => {
    const axes = [0, 1, 2].filter(i => f.n[i] === 0);
    const [a, b] = axes;
    const sa = v[a] ? 1 : -1, sb = v[b] ? 1 : -1;
    const o1 = f.n.slice(), o2 = f.n.slice(), o3 = f.n.slice();
    o1[a] += sa; o2[b] += sb; o3[a] += sa; o3[b] += sb;
    return [o1, o2, o3];
  });
}
const AOB = [0.5, 0.66, 0.83, 1.0];

function newBuf() { return { p: [], n: [], u: [], c: [], i: [] }; }
function buildMesh(ch) {
  const O = newBuf(), T = newBuf();
  const { data, cx, cz } = ch;
  const bx = cx * CS, bz = cz * CS;
  const get = (x, y, z) => {
    if (x >= 0 && x < CS && z >= 0 && z < CS && y >= 0 && y < CH) return data[cidx(x, y, z)];
    return getBlock(bx + x, y, bz + z);
  };
  const top = Math.min(CH - 1, ch.maxY + 1);
  for (let y = 0; y <= top; y++) for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    const id = data[cidx(x, y, z)];
    if (!id) continue;
    const opaque = isOpaque(id);
    const B = opaque ? O : T;
    const tiles = BLOCKS[id].tiles;
    for (const f of FACES) {
      const nid = get(x + f.n[0], y + f.n[1], z + f.n[2]);
      if (opaque) { if (isOpaque(nid)) continue; }
      else if (id === WATER) { if (nid !== AIR) continue; }
      else if (nid === id || isOpaque(nid)) continue;
      const tile = tiles[f.slot];
      const tu = (tile % ACOLS) / ACOLS, tv = 1 - (Math.floor(tile / ACOLS) + 1) / AROWS;
      const eps = 0.0008;
      const base = B.p.length / 3;
      const aoArr = [0, 0, 0, 0];
      const lower = id === WATER && get(x, y + 1, z) !== WATER;
      for (let k = 0; k < 4; k++) {
        const v = f.c[k];
        B.p.push(bx + x + v[0], y + v[1] - (lower && v[1] === 1 ? 0.12 : 0), bz + z + v[2]);
        B.n.push(f.n[0], f.n[1], f.n[2]);
        B.u.push(tu + (v[3] * (1 - 2 * eps) + eps) / ACOLS, tv + (v[4] * (1 - 2 * eps) + eps) / AROWS);
        let ao = 3;
        if (opaque) {
          const o = f.ao[k];
          const s1 = isOpaque(get(x + o[0][0], y + o[0][1], z + o[0][2])) ? 1 : 0;
          const s2 = isOpaque(get(x + o[1][0], y + o[1][1], z + o[1][2])) ? 1 : 0;
          const cn = isOpaque(get(x + o[2][0], y + o[2][1], z + o[2][2])) ? 1 : 0;
          ao = (s1 && s2) ? 0 : 3 - (s1 + s2 + cn);
        }
        aoArr[k] = ao;
        const c = f.sh * AOB[ao];
        B.c.push(c, c, c);
      }
      if (aoArr[0] + aoArr[3] > aoArr[1] + aoArr[2]) B.i.push(base, base + 1, base + 3, base, base + 3, base + 2);
      else B.i.push(base, base + 1, base + 2, base + 2, base + 1, base + 3);
    }
  }
  return [O, T];
}
function toMesh(B, mat, order) {
  if (!B.i.length) return null;
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(B.p), 3));
  g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(B.n), 3));
  g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(B.u), 2));
  g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(B.c), 3));
  g.setIndex(new THREE.BufferAttribute(new Uint32Array(B.i), 1));
  g.computeBoundingSphere();
  const m = new THREE.Mesh(g, mat);
  m.renderOrder = order;
  return m;
}
function remesh(ch) {
  if (ch.mesh) { scene.remove(ch.mesh); ch.mesh.geometry.dispose(); ch.mesh = null; }
  if (ch.tmesh) { scene.remove(ch.tmesh); ch.tmesh.geometry.dispose(); ch.tmesh = null; }
  const [O, T] = buildMesh(ch);
  ch.mesh = toMesh(O, matOpaque, 0);
  ch.tmesh = toMesh(T, matTrans, 1);
  if (ch.mesh) scene.add(ch.mesh);
  if (ch.tmesh) scene.add(ch.tmesh);
  ch.meshed = true;
}
function disposeChunk(ch) {
  if (ch.mesh) { scene.remove(ch.mesh); ch.mesh.geometry.dispose(); }
  if (ch.tmesh) { scene.remove(ch.tmesh); ch.tmesh.geometry.dispose(); }
  chunks.delete(key(ch.cx, ch.cz));
}
function hasAllNeighbors(cx, cz) {
  for (let dz = -1; dz <= 1; dz++) for (let dx = -1; dx <= 1; dx++) if (!chunks.has(key(cx + dx, cz + dz))) return false;
  return true;
}

function setBlock(x, y, z, id) {
  if (y < 0 || y >= CH) return;
  const cx = x >> 4, cz = z >> 4, ch = chunks.get(key(cx, cz));
  if (!ch) return;
  const lx = x & 15, lz = z & 15, i = cidx(lx, y, lz);
  ch.data[i] = id;
  if (id && y > ch.maxY) ch.maxY = y;
  const k = key(cx, cz);
  (edits[k] || (edits[k] = {}))[i] = id;
  saveDirty = true;
  remesh(ch);
  const nb = (dx, dz) => { const n = chunks.get(key(cx + dx, cz + dz)); if (n) remesh(n); };
  if (lx === 0) nb(-1, 0); if (lx === 15) nb(1, 0);
  if (lz === 0) nb(0, -1); if (lz === 15) nb(0, 1);
}

// offsets de chunks ordenados por distancia
let offsets = [];
function buildOffsets() {
  offsets = [];
  const R = RD + 1;
  for (let dz = -R; dz <= R; dz++) for (let dx = -R; dx <= R; dx++) {
    const d = dx * dx + dz * dz;
    if (d <= R * R + 1) offsets.push([dx, dz, d]);
  }
  offsets.sort((a, b) => a[2] - b[2]);
}
buildOffsets();

let lastPcx = 1e9, lastPcz = 1e9;
function updateChunks(maxGen, maxMesh) {
  const pcx = Math.floor(player.x) >> 4, pcz = Math.floor(player.z) >> 4;
  if (pcx !== lastPcx || pcz !== lastPcz) {
    lastPcx = pcx; lastPcz = pcz;
    const lim = (RD + 3) * (RD + 3);
    for (const ch of Array.from(chunks.values())) {
      const dx = ch.cx - pcx, dz = ch.cz - pcz;
      if (dx * dx + dz * dz > lim) disposeChunk(ch);
    }
  }
  let g = 0, m = 0;
  for (const [dx, dz] of offsets) {
    if (!chunks.has(key(pcx + dx, pcz + dz))) { genChunk(pcx + dx, pcz + dz); if (++g >= maxGen) break; }
  }
  const R2 = RD * RD + 1;
  for (const [dx, dz, d] of offsets) {
    if (d > R2) break;
    const ch = chunks.get(key(pcx + dx, pcz + dz));
    if (ch && !ch.meshed && hasAllNeighbors(ch.cx, ch.cz)) { remesh(ch); if (++m >= maxMesh) break; }
  }
}

// ---------------------------------------------------------------- jogador
const player = { x: 8.5, y: 40, z: 8.5, vx: 0, vy: 0, vz: 0, yaw: 0, pitch: 0, onGround: false, fly: false, inWater: false };
const PW = 0.3, PH = 1.8, EYE = 1.62;

function collides(px, py, pz) {
  const e = 1e-4;
  for (let y = Math.floor(py + e); y <= Math.floor(py + PH - e); y++)
    for (let z = Math.floor(pz - PW + e); z <= Math.floor(pz + PW - e); z++)
      for (let x = Math.floor(px - PW + e); x <= Math.floor(px + PW - e); x++)
        if (solidAt(x, y, z)) return true;
  return false;
}
function treeNear(x, z, r) {
  for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) if (treeAt(x + dx, z + dz)) return true;
  return false;
}
function findSpawn() {
  for (let r = 0; r < 200; r += 3) {
    for (let a = 0; a < 12; a++) {
      const x = Math.round(Math.cos(a * Math.PI / 6) * r) + 8, z = Math.round(Math.sin(a * Math.PI / 6) * r) + 8;
      const h = heightAt(x, z);
      if (h > SEA + 1 && h < 38 && !treeNear(x, z, 4)) return [x, h, z];
    }
  }
  return [8, Math.max(heightAt(8, 8), SEA), 8];
}

const keys = {};
let lastSpace = 0;
function physics(dt) {
  const p = player;
  p.inWater = getBlock(Math.floor(p.x), Math.floor(p.y + 0.5), Math.floor(p.z)) === WATER;
  let fx = 0, fz = 0;
  if (keys.KeyW || keys.ArrowUp && !fallback) fz -= 1;
  if (keys.KeyS) fz += 1;
  if (keys.KeyA) fx -= 1;
  if (keys.KeyD) fx += 1;
  const len = Math.hypot(fx, fz) || 1; fx /= len; fz /= len;
  const sy = Math.sin(p.yaw), cy = Math.cos(p.yaw);
  const wx = fx * cy + fz * sy, wz = -fx * sy + fz * cy;
  const sprint = keys.ShiftLeft || keys.ShiftRight;
  let speed = p.fly ? (sprint ? 20 : 11) : (sprint ? 6.4 : 4.3);
  if (p.inWater && !p.fly) speed *= 0.6;
  const k = Math.min(1, dt * (p.onGround || p.fly || p.inWater ? 14 : 3.5));
  p.vx += (wx * speed - p.vx) * k;
  p.vz += (wz * speed - p.vz) * k;
  if (p.fly) {
    const ty = (keys.Space ? 1 : 0) - ((keys.ShiftLeft || keys.ShiftRight) ? 1 : 0);
    p.vy += (ty * 9 - p.vy) * Math.min(1, dt * 10);
  } else if (p.inWater) {
    p.vy -= 9 * dt;
    if (keys.Space) p.vy += 22 * dt;
    p.vy = Math.max(-3, Math.min(3.2, p.vy));
  } else {
    p.vy -= 28 * dt;
    if (p.vy < -40) p.vy = -40;
    if (keys.Space && p.onGround) { p.vy = 8.6; p.onGround = false; }
  }
  let nx = p.x + p.vx * dt;
  if (collides(nx, p.y, p.z)) p.vx = 0; else p.x = nx;
  let nz = p.z + p.vz * dt;
  if (collides(p.x, p.y, nz)) p.vz = 0; else p.z = nz;
  let ny = p.y + p.vy * dt;
  if (collides(p.x, ny, p.z)) {
    if (p.vy < 0) p.onGround = true;
    p.vy = 0;
  } else { p.y = ny; p.onGround = false; }
  if (p.fly && p.onGround) p.fly = false;
  if (p.y < -20) respawn();
}
function respawn() {
  const s = findSpawn();
  player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = s[1] + 3; player.vx = player.vy = player.vz = 0;
}

// ---------------------------------------------------------------- raycast de voxels
function raycast(maxD) {
  const o = camera.position;
  const d = new THREE.Vector3(0, 0, -1).applyQuaternion(camera.quaternion);
  let x = Math.floor(o.x), y = Math.floor(o.y), z = Math.floor(o.z);
  const sx = Math.sign(d.x), sy = Math.sign(d.y), sz = Math.sign(d.z);
  const tdx = d.x ? Math.abs(1 / d.x) : 1e30, tdy = d.y ? Math.abs(1 / d.y) : 1e30, tdz = d.z ? Math.abs(1 / d.z) : 1e30;
  let tx = d.x ? ((sx > 0 ? x + 1 - o.x : o.x - x) * tdx) : 1e30;
  let ty = d.y ? ((sy > 0 ? y + 1 - o.y : o.y - y) * tdy) : 1e30;
  let tz = d.z ? ((sz > 0 ? z + 1 - o.z : o.z - z) * tdz) : 1e30;
  let nx = 0, ny = 0, nz = 0, t = 0;
  while (t <= maxD) {
    const id = getBlock(x, y, z);
    if (isSolid(id)) return { x, y, z, id, nx, ny, nz };
    if (tx < ty && tx < tz) { x += sx; t = tx; tx += tdx; nx = -sx; ny = 0; nz = 0; }
    else if (ty < tz) { y += sy; t = ty; ty += tdy; nx = 0; ny = -sy; nz = 0; }
    else { z += sz; t = tz; tz += tdz; nx = 0; ny = 0; nz = -sz; }
  }
  return null;
}

// ---------------------------------------------------------------- particulas e som
const particles = [];
const pgeo = new THREE.BoxGeometry(0.14, 0.14, 0.14);
const pmats = {};
function spawnParticles(x, y, z, id) {
  const tile = BLOCKS[id].tiles[2], c = tileColors[tile];
  const mk = pmats[tile] || (pmats[tile] = new THREE.MeshLambertMaterial({ color: new THREE.Color(c[0] / 255, c[1] / 255, c[2] / 255) }));
  for (let i = 0; i < 10; i++) {
    const m = new THREE.Mesh(pgeo, mk);
    m.position.set(x + 0.2 + Math.random() * 0.6, y + 0.2 + Math.random() * 0.6, z + 0.2 + Math.random() * 0.6);
    scene.add(m);
    particles.push({ m, vx: (Math.random() - 0.5) * 3, vy: Math.random() * 3 + 1, vz: (Math.random() - 0.5) * 3, life: 0.7 });
  }
}
function updateParticles(dt) {
  for (let i = particles.length - 1; i >= 0; i--) {
    const p = particles[i];
    p.vy -= 16 * dt; p.life -= dt;
    p.m.position.x += p.vx * dt; p.m.position.y += p.vy * dt; p.m.position.z += p.vz * dt;
    if (p.life <= 0) { scene.remove(p.m); particles.splice(i, 1); }
  }
}
let actx2 = null, muted = false;
function sfx(kind) {
  if (muted) return;
  try {
    actx2 = actx2 || new (window.AudioContext || window.webkitAudioContext)();
    const t = actx2.currentTime, g = actx2.createGain();
    g.connect(actx2.destination);
    if (kind === 'break') {
      const len = Math.floor(actx2.sampleRate * 0.13), buf = actx2.createBuffer(1, len, actx2.sampleRate), d = buf.getChannelData(0);
      for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len);
      const s = actx2.createBufferSource(), f = actx2.createBiquadFilter();
      f.type = 'lowpass'; f.frequency.value = 1400;
      s.buffer = buf; s.connect(f); f.connect(g);
      g.gain.setValueAtTime(0.35, t); s.start(t);
    } else {
      const o = actx2.createOscillator();
      o.type = 'square'; o.frequency.setValueAtTime(190, t); o.frequency.exponentialRampToValueAtTime(70, t + 0.1);
      o.connect(g); g.gain.setValueAtTime(0.12, t); g.gain.exponentialRampToValueAtTime(0.001, t + 0.12);
      o.start(t); o.stop(t + 0.13);
    }
  } catch (e) { /* sem audio */ }
}

// ---------------------------------------------------------------- interface (hotbar)
let selected = 0;
const hotbarEl = document.getElementById('hotbar');
const nameEl = document.getElementById('blockname');
let nameTimer = 0;
function iconFor(id) {
  const c = document.createElement('canvas'); c.width = 40; c.height = 40;
  const g = c.getContext('2d'); g.imageSmoothingEnabled = false;
  const tl = BLOCKS[id].tiles;
  const k = 18 / 16;
  const face = (tile, m, shade) => {
    g.save(); g.setTransform(m[0], m[1], m[2], m[3], m[4], m[5]);
    g.drawImage(atlas, (tile % ACOLS) * TILE, Math.floor(tile / ACOLS) * TILE, TILE, TILE, 0, 0, TILE, TILE);
    if (shade) { g.fillStyle = 'rgba(0,0,0,' + shade + ')'; g.fillRect(0, 0, TILE, TILE); }
    g.restore();
  };
  face(tl[0], [k, 0.5 * k, -k, 0.5 * k, 20, 2], 0);
  face(tl[2], [k, 0.5 * k, 0, k, 2, 11], 0.18);
  face(tl[2], [k, -0.5 * k, 0, k, 20, 20], 0.34);
  return c;
}
HOTBAR.forEach((id, i) => {
  const s = document.createElement('div'); s.className = 'slot';
  s.appendChild(iconFor(id));
  const n = document.createElement('i'); n.textContent = i + 1; s.appendChild(n);
  s.addEventListener('mousedown', e => { e.stopPropagation(); selectSlot(i); });
  hotbarEl.appendChild(s);
});
function selectSlot(i) {
  selected = (i + HOTBAR.length) % HOTBAR.length;
  [...hotbarEl.children].forEach((el, j) => el.classList.toggle('sel', j === selected));
  nameEl.textContent = BLOCKS[HOTBAR[selected]].name;
  nameEl.style.opacity = 1; nameTimer = 1.6;
}
selectSlot(0);

// ---------------------------------------------------------------- entrada
const overlay = document.getElementById('overlay');
const loadingEl = document.getElementById('loading');
let locked = false, fallback = false, playing = false;
const active = () => playing && (locked || fallback);

function setPlaying(on) {
  playing = on;
  overlay.style.display = on ? 'none' : 'flex';
  if (!on) for (const k in keys) keys[k] = false;
}
function startPlay() {
  fallback = false;
  setPlaying(true);
  sfx('place');
  try {
    const r = canvas.requestPointerLock();
    if (r && r.catch) r.catch(() => { fallback = true; });
  } catch (e) { fallback = true; }
  setTimeout(() => { if (!locked && playing) fallback = true; }, 400);
}
document.getElementById('play').addEventListener('click', startPlay);
document.addEventListener('pointerlockchange', () => {
  locked = document.pointerLockElement === canvas;
  if (locked) fallback = false;
  else if (playing && !fallback) setPlaying(false);
});
document.addEventListener('pointerlockerror', () => { fallback = true; });
document.getElementById('dist').addEventListener('change', e => { RD = +e.target.value; buildOffsets(); lastPcx = 1e9; setFog(); });
document.getElementById('newworld').addEventListener('click', () => {
  SEED = (Math.random() * 1e9 | 0); edits = {};
  for (const ch of Array.from(chunks.values())) disposeChunk(ch);
  clearMobs();
  lastPcx = 1e9; respawn(); saveDirty = true; saveNow();
  const s = findSpawn(); player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = 80;
  preload(2); respawn();
});

document.addEventListener('keydown', e => {
  if (e.code === 'Escape' && fallback && playing) { setPlaying(false); return; }
  if (!active()) return;
  if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Tab'].includes(e.code)) e.preventDefault();
  if (e.repeat) return;
  keys[e.code] = true;
  if (e.code === 'Space') {
    const now = performance.now();
    if (now - lastSpace < 280) { player.fly = !player.fly; player.vy = 0; }
    lastSpace = now;
  }
  if (e.code === 'KeyF') { player.fly = !player.fly; player.vy = 0; }
  if (e.code === 'KeyM') muted = !muted;
  if (e.code.startsWith('Digit')) { const n = +e.code.slice(5); if (n >= 1 && n <= 9) selectSlot(n - 1); }
});
document.addEventListener('keyup', e => { keys[e.code] = false; });
window.addEventListener('blur', () => { for (const k in keys) keys[k] = false; });
document.addEventListener('wheel', e => { if (active()) selectSlot(selected + (e.deltaY > 0 ? 1 : -1)); }, { passive: true });
document.addEventListener('contextmenu', e => e.preventDefault());

const LOOK = 0.0022;
function look(dx, dy) {
  player.yaw -= dx * LOOK;
  player.pitch = Math.max(-1.55, Math.min(1.55, player.pitch - dy * LOOK));
}
let drag = null;
document.addEventListener('mousemove', e => {
  if (!active()) return;
  if (locked) { look(e.movementX, e.movementY); return; }
  if (drag && e.buttons) {
    const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
    if (drag.moved || Math.hypot(dx, dy) > 4) { drag.moved = true; look(e.movementX, e.movementY); }
  }
});
let holdL = 0, holdR = 0, mouseL = false, mouseR = false;
canvas.addEventListener('mousedown', e => {
  if (!active()) return;
  if (e.button === 0) { mouseL = true; if (locked) { doBreak(); holdL = 0.22; } }
  if (e.button === 2) { mouseR = true; if (locked) { doPlace(); holdR = 0.25; } }
  if (e.button === 1) { e.preventDefault(); doPick(); }
  if (!locked) drag = { x: e.clientX, y: e.clientY, moved: false, button: e.button };
});
window.addEventListener('mouseup', e => {
  if (e.button === 0) mouseL = false;
  if (e.button === 2) mouseR = false;
  if (drag && !locked && !drag.moved && active()) {
    if (e.button === 0) doBreak();
    if (e.button === 2) doPlace();
  }
  drag = null;
});

let target = null;
function doBreak() {
  const mh = mobUnderCrosshair(4.5);
  if (mh && (!target || mh.t < Math.hypot(target.x + 0.5 - camera.position.x, target.y + 0.5 - camera.position.y, target.z + 0.5 - camera.position.z) - 0.4)) {
    hitMob(mh.m); return;
  }
  if (!target) return;
  const { x, y, z, id } = target;
  if (y <= 0) return;
  setBlock(x, y, z, AIR);
  spawnParticles(x, y, z, id);
  sfx('break');
}
function doPlace() {
  if (!target) return;
  const x = target.x + target.nx, y = target.y + target.ny, z = target.z + target.nz;
  const cur = getBlock(x, y, z);
  if (cur !== AIR && cur !== WATER) return;
  const p = player;
  // nao colocar dentro do proprio corpo
  if (x + 1 > p.x - PW && x < p.x + PW && z + 1 > p.z - PW && z < p.z + PW && y + 1 > p.y && y < p.y + PH) return;
  setBlock(x, y, z, HOTBAR[selected]);
  sfx('place');
}
function doPick() {
  if (!target) return;
  const i = HOTBAR.indexOf(target.id);
  if (i >= 0) selectSlot(i);
}

// ---------------------------------------------------------------- ciclo dia/noite
const DAY_LEN = 300;
let timeOfDay = (save && save.t != null) ? save.t : 0.12; // 0..1 ; 0.25 = meio-dia
const cDay = new THREE.Color(0x87c5ff), cNight = new THREE.Color(0x060a1c), cDusk = new THREE.Color(0xff8f5a);
const skyCol = new THREE.Color(), tmpC = new THREE.Color();
const sunDir = new THREE.Vector3();
let underwater = false;
function setFog() {
  const far = RD * CS;
  scene.fog.near = underwater ? 0.5 : far * 0.55;
  scene.fog.far = underwater ? 22 : far * 0.98;
}
function updateSky(dt) {
  timeOfDay = (timeOfDay + dt / DAY_LEN) % 1;
  const a = timeOfDay * Math.PI * 2;
  sunDir.set(Math.cos(a) * 0.35, Math.sin(a), Math.cos(a) * 0.93).normalize();
  const elev = sunDir.y;
  const day = THREE.MathUtils.smoothstep(elev, -0.12, 0.22);
  skyCol.copy(cNight).lerp(cDay, day);
  const dusk = Math.max(0, 1 - Math.abs(elev) / 0.3) * 0.65;
  skyCol.lerp(cDusk, dusk);
  if (underwater) skyCol.setRGB(0.1, 0.3, 0.62).multiplyScalar(0.25 + 0.75 * day);
  scene.background.copy(skyCol);
  scene.fog.color.copy(skyCol);
  ambient.intensity = 0.3 + 0.42 * day;
  ambient.color.setRGB(0.85 + 0.15 * day, 0.9 + 0.1 * day, 1);
  const moonUp = elev < 0;
  sunLight.position.copy(sunDir); if (moonUp) sunLight.position.negate();
  sunLight.intensity = moonUp ? 0.18 * (1 - day) : 0.25 + 0.55 * day;
  sunLight.color.set(moonUp ? 0x8fa2ff : 0xffffff).lerp(cDusk, dusk * 0.5);
  sky.position.copy(camera.position);
  sunMesh.position.copy(sunDir).multiplyScalar(300); sunMesh.lookAt(camera.position);
  moonMesh.position.copy(sunDir).multiplyScalar(-300); moonMesh.lookAt(camera.position);
  sunMesh.visible = elev > -0.2; moonMesh.visible = elev < 0.2;
  starMat.opacity = Math.max(0, 1 - day * 1.6) * 0.9;
  stars.rotation.z = timeOfDay * Math.PI * 2;
}

// ---------------------------------------------------------------- salvar
function saveNow() {
  if (!saveDirty) return;
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify({
      seed: SEED, edits, t: timeOfDay,
      player: { x: player.x, y: player.y, z: player.z, yaw: player.yaw, pitch: player.pitch },
    }));
    saveDirty = false;
  } catch (e) { /* armazenamento indisponivel */ }
}
setInterval(() => { saveDirty = true; saveNow(); }, 6000);
document.addEventListener('visibilitychange', () => { saveDirty = true; saveNow(); });

// ---------------------------------------------------------------- criaturas (mobs)
// Lanudo: bicho felpudo e pacifico. Pulinho: gelatina que pula. Sombrinho: duende da noite que persegue e empurra.
const MOBS = {
  lanudo:    { r: 0.45, h: 1.2, hp: 3, color: [240, 232, 214] },
  pulinho:   { r: 0.4,  h: 0.8, hp: 3, color: [79, 214, 196] },
  sombrinho: { r: 0.32, h: 1.9, hp: 2, color: [74, 55, 114] },
  orelhudo:  { r: 0.3,  h: 0.7, hp: 2, color: [194, 165, 137] },
  patota:    { r: 0.32, h: 0.8, hp: 2, color: [244, 208, 63] },
  peixinho:  { r: 0.25, h: 0.35, hp: 1, color: [255, 140, 60] },
  borboleta: { r: 0.2,  h: 0.3, hp: 1, color: [120, 170, 255] },
};
const mobs = [];
const mobMats = {};
function mmat(color, basic, opacity) {
  const k = color + (basic ? 'b' : 'l') + (opacity || 1);
  if (!mobMats[k]) {
    mobMats[k] = basic ? new THREE.MeshBasicMaterial({ color })
      : new THREE.MeshLambertMaterial({ color, transparent: opacity < 1, opacity: opacity || 1 });
  }
  return mobMats[k];
}
function mbox(parent, w, h, d, color, x, y, z, basic, opacity) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mmat(color, basic, opacity));
  m.position.set(x, y, z); parent.add(m); return m;
}
function buildMob(type) {
  const g = new THREE.Group(), o = { g, legs: [], body: null };
  if (type === 'lanudo') {
    o.body = mbox(g, 0.9, 0.7, 1.2, 0xf2ead7, 0, 0.78, 0);
    mbox(g, 0.62, 0.16, 0.8, 0xffffff, 0, 1.18, -0.05);
    mbox(g, 0.5, 0.5, 0.5, 0xc9a37a, 0, 1.0, 0.75);
    mbox(g, 0.1, 0.1, 0.05, 0x222222, -0.13, 1.08, 1.01);
    mbox(g, 0.1, 0.1, 0.05, 0x222222, 0.13, 1.08, 1.01);
    mbox(g, 0.14, 0.2, 0.1, 0xb08a62, -0.3, 1.3, 0.7);
    mbox(g, 0.14, 0.2, 0.1, 0xb08a62, 0.3, 1.3, 0.7);
    for (const [lx, lz] of [[-0.28, 0.4], [0.28, 0.4], [-0.28, -0.4], [0.28, -0.4]]) {
      const leg = new THREE.Group(); leg.position.set(lx, 0.45, lz); g.add(leg);
      mbox(leg, 0.22, 0.45, 0.22, 0xb08a62, 0, -0.22, 0);
      o.legs.push(leg);
    }
  } else if (type === 'pulinho') {
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.8, 0.8, 0.8, 0x4fd6c4, 0, 0.4, 0, false, 0.78);
    mbox(o.body, 0.34, 0.34, 0.34, 0x1f7f77, 0, 0.4, 0);
    mbox(o.body, 0.12, 0.14, 0.04, 0x10302d, -0.17, 0.5, 0.41, true);
    mbox(o.body, 0.12, 0.14, 0.04, 0x10302d, 0.17, 0.5, 0.41, true);
  } else if (type === 'orelhudo') {
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.4, 0.4, 0.6, 0xc2a589, 0, 0.3, 0);
    mbox(o.body, 0.3, 0.3, 0.3, 0xcdb299, 0, 0.5, 0.36);
    mbox(o.body, 0.07, 0.3, 0.07, 0xc2a589, -0.08, 0.82, 0.34);
    mbox(o.body, 0.07, 0.3, 0.07, 0xc2a589, 0.08, 0.82, 0.34);
    mbox(o.body, 0.06, 0.06, 0.04, 0x222222, -0.09, 0.55, 0.52);
    mbox(o.body, 0.06, 0.06, 0.04, 0x222222, 0.09, 0.55, 0.52);
    mbox(o.body, 0.16, 0.16, 0.12, 0xffffff, 0, 0.34, -0.34);
  } else if (type === 'patota') {
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.5, 0.4, 0.62, 0xf4d03f, 0, 0.42, 0);
    mbox(o.body, 0.12, 0.28, 0.4, 0xe0b92a, -0.3, 0.45, -0.02);
    mbox(o.body, 0.12, 0.28, 0.4, 0xe0b92a, 0.3, 0.45, -0.02);
    mbox(o.body, 0.3, 0.3, 0.3, 0xf4d03f, 0, 0.8, 0.28);
    mbox(o.body, 0.2, 0.08, 0.18, 0xf08a24, 0, 0.76, 0.5);
    mbox(o.body, 0.06, 0.06, 0.04, 0x222222, -0.1, 0.86, 0.44);
    mbox(o.body, 0.06, 0.06, 0.04, 0x222222, 0.1, 0.86, 0.44);
    mbox(o.body, 0.1, 0.22, 0.1, 0xf08a24, -0.12, 0.11, 0.05);
    mbox(o.body, 0.1, 0.22, 0.1, 0xf08a24, 0.12, 0.11, 0.05);
  } else if (type === 'peixinho') {
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.2, 0.26, 0.5, 0xff8c3c, 0, 0.18, 0);
    mbox(o.body, 0.04, 0.12, 0.2, 0xffd0a0, 0, 0.36, 0);
    mbox(o.body, 0.05, 0.04, 0.05, 0x111111, -0.11, 0.22, 0.17);
    mbox(o.body, 0.05, 0.04, 0.05, 0x111111, 0.11, 0.22, 0.17);
    const tail = new THREE.Group(); tail.position.set(0, 0.18, -0.25); o.body.add(tail);
    mbox(tail, 0.04, 0.26, 0.2, 0xffb06a, 0, 0, -0.1);
    o.legs.push(tail);
  } else if (type === 'borboleta') {
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.06, 0.06, 0.26, 0x2b2b3a, 0, 0.15, 0);
    for (const s of [-1, 1]) {
      const w = new THREE.Group(); w.position.set(s * 0.03, 0.17, 0); o.body.add(w);
      mbox(w, 0.3, 0.02, 0.26, s < 0 ? 0x78aaff : 0xa38cff, s * 0.15, 0, 0);
      o.legs.push(w);
    }
  } else {
    o.body = mbox(g, 0.7, 1.1, 0.5, 0x3b2a5c, 0, 0.8, 0);
    mbox(g, 0.6, 0.5, 0.6, 0x4a3772, 0, 1.65, 0);
    mbox(g, 0.14, 0.1, 0.05, 0xffe14a, -0.14, 1.7, 0.31, true);
    mbox(g, 0.14, 0.1, 0.05, 0xffe14a, 0.14, 1.7, 0.31, true);
    mbox(g, 0.14, 0.14, 0.6, 0x3b2a5c, -0.42, 1.25, 0.3);
    mbox(g, 0.14, 0.14, 0.6, 0x3b2a5c, 0.42, 1.25, 0.3);
    mbox(g, 0.22, 0.4, 0.22, 0x2a1d44, -0.18, 0.2, 0);
    mbox(g, 0.22, 0.4, 0.22, 0x2a1d44, 0.18, 0.2, 0);
  }
  return o;
}
function addMob(type, x, y, z) {
  const d = MOBS[type], o = buildMob(type);
  scene.add(o.g);
  mobs.push({ type, g: o.g, legs: o.legs, body: o.body, x, y, z, vx: 0, vy: 0, vz: 0, r: d.r, h: d.h, hp: d.hp,
    onGround: false, t: Math.random() * 2, heading: Math.random() * 6.28, moving: false, cd: 0, panic: 0, walk: 0 });
}
function removeMob(m) {
  scene.remove(m.g);
  const i = mobs.indexOf(m); if (i >= 0) mobs.splice(i, 1);
}
function clearMobs() { while (mobs.length) removeMob(mobs[0]); }
function mobCollides(m, px, py, pz) {
  const e = 1e-4;
  for (let y = Math.floor(py + e); y <= Math.floor(py + m.h - e); y++)
    for (let z = Math.floor(pz - m.r + e); z <= Math.floor(pz + m.r - e); z++)
      for (let x = Math.floor(px - m.r + e); x <= Math.floor(px + m.r - e); x++)
        if (solidAt(x, y, z)) return true;
  return false;
}
function groundAt(x, z) {
  const ch = chunks.get(key(x >> 4, z >> 4));
  if (!ch) return null;
  for (let y = Math.min(CH - 2, ch.maxY + 1); y > 0; y--) {
    const id = ch.data[cidx(x & 15, y, z & 15)];
    if (id === WATER) return null;
    if (isSolid(id)) return { y, id };
  }
  return null;
}
function isNight() { return sunDir.y < 0.02; }
let spawnTimer = 0;
function trySpawn() {
  const night = isNight();
  const count = t => mobs.filter(m => m.type === t).length;
  const hostile = count('sombrinho'), fish = count('peixinho'), flies = count('borboleta');
  const calm = mobs.length - hostile - fish - flies;
  for (let tries = 0; tries < 8; tries++) {
    const a = Math.random() * Math.PI * 2, d = 14 + Math.random() * 26;
    const x = Math.floor(player.x + Math.cos(a) * d), z = Math.floor(player.z + Math.sin(a) * d);
    // peixes: colunas d'agua com pelo menos 3 blocos de fundo
    if (fish < 9 && getBlock(x, SEA, z) === WATER && getBlock(x, SEA - 2, z) === WATER && getBlock(x, SEA - 1, z) === WATER) {
      addMob('peixinho', x + 0.5, SEA - 1 - Math.random(), z + 0.5); return;
    }
    const g = groundAt(x, z);
    if (!g || g.id === LEAVES) continue;
    const px = x + 0.5, pz = z + 0.5, py = g.y + 1;
    if (night && hostile < 6 && Math.random() < 0.7) { addMob('sombrinho', px, py, pz); return; }
    if (!night && flies < 6 && g.id === GRASS && Math.random() < 0.3) { addMob('borboleta', px, py + 1.5, pz); return; }
    if (calm < 16 && g.id === GRASS) {
      const r = Math.random();
      const nearWater = g.y <= SEA + 3 && (getBlock(x + 3, SEA, z) === WATER || getBlock(x - 3, SEA, z) === WATER || getBlock(x, SEA, z + 3) === WATER || getBlock(x, SEA, z - 3) === WATER);
      addMob(nearWater && r < 0.5 ? 'patota' : (r < 0.35 ? 'lanudo' : (r < 0.6 ? 'orelhudo' : (r < 0.8 ? 'patota' : 'pulinho'))), px, py, pz);
      return;
    }
  }
}
function updateMob(m, dt) {
  const dxp = player.x - m.x, dzp = player.z - m.z, dist = Math.hypot(dxp, dzp);
  m.t -= dt; m.cd -= dt; m.panic -= dt;
  if (m.type === 'peixinho') { updateFish(m, dt, dxp, dzp); return; }
  if (m.type === 'borboleta') { updateButterfly(m, dt); return; }
  const hopper = m.type === 'pulinho' || m.type === 'orelhudo';
  let speed = 0;
  if (m.type === 'sombrinho') {
    if (dist < 22) { m.heading = Math.atan2(dxp, dzp); speed = 2.7; }
    else if (m.t <= 0) { m.heading = Math.random() * 6.28; m.moving = !m.moving; m.t = 1 + Math.random() * 2; }
    if (!m.moving && dist >= 22) speed = 0; else if (dist >= 22) speed = 1.2;
    if (dist < 1.0 && Math.abs(player.y - m.y) < 1.8 && m.cd <= 0) {
      const nx = dxp / (dist || 1), nz = dzp / (dist || 1);
      player.vx += nx * 9; player.vz += nz * 9; player.vy = 5.5; player.onGround = false;
      m.cd = 1.1; sfx('break');
    }
  } else if (m.type === 'lanudo' || m.type === 'patota') {
    if (m.panic > 0) { m.heading = Math.atan2(-dxp, -dzp); speed = 3.4; }
    else {
      if (m.t <= 0) { m.moving = Math.random() < 0.6; m.heading = Math.random() * 6.28; m.t = 1.5 + Math.random() * 3; }
      speed = m.moving ? (m.type === 'patota' ? 0.9 : 1.0) : 0;
    }
  } else { // pulinho e orelhudo: andam aos pulos
    if (m.onGround && m.t <= 0) {
      m.heading = m.panic > 0 ? Math.atan2(-dxp, -dzp) : Math.random() * 6.28;
      const rabbit = m.type === 'orelhudo';
      const s = m.panic > 0 ? 4.5 : (rabbit ? 3 : 2.4);
      m.vx = Math.sin(m.heading) * s; m.vz = Math.cos(m.heading) * s; m.vy = rabbit ? 5.2 : 6.6; m.onGround = false;
      m.t = (rabbit ? 0.5 : 0.7) + Math.random() * (rabbit ? 2.2 : 1.6);
    }
  }
  if (!hopper) {
    const k = Math.min(1, dt * 8);
    m.vx += (Math.sin(m.heading) * speed - m.vx) * k;
    m.vz += (Math.cos(m.heading) * speed - m.vz) * k;
  } else if (m.onGround) { m.vx *= 0.8; m.vz *= 0.8; }
  const inWater = getBlock(Math.floor(m.x), Math.floor(m.y + 0.3), Math.floor(m.z)) === WATER;
  m.vy -= (inWater ? 4 : 26) * dt;
  if (inWater) m.vy = Math.min(2.2, Math.max(m.vy, -1.5) + 10 * dt);
  if (m.vy < -30) m.vy = -30;
  let blocked = false;
  const nx = m.x + m.vx * dt;
  if (mobCollides(m, nx, m.y, m.z)) { m.vx = 0; blocked = true; } else m.x = nx;
  const nz = m.z + m.vz * dt;
  if (mobCollides(m, m.x, m.y, nz)) { m.vz = 0; blocked = true; } else m.z = nz;
  const ny = m.y + m.vy * dt;
  if (mobCollides(m, m.x, ny, m.z)) { if (m.vy < 0) m.onGround = true; m.vy = 0; }
  else { m.y = ny; m.onGround = false; }
  if (blocked && m.onGround && !hopper) { m.vy = 7.6; m.onGround = false; }
  // visual
  m.g.position.set(m.x, m.y, m.z);
  const target = Math.atan2(Math.sin(m.heading), Math.cos(m.heading));
  if (speed > 0 || hopper) m.g.rotation.y = target;
  m.walk += Math.hypot(m.vx, m.vz) * dt * 3.2;
  if (m.type === 'lanudo') {
    const sw = Math.sin(m.walk) * 0.7 * Math.min(1, Math.hypot(m.vx, m.vz));
    m.legs.forEach((l, i) => { l.rotation.x = (i === 0 || i === 3 ? sw : -sw); });
  } else if (hopper) {
    const s = m.onGround ? 0.82 + Math.max(0, 0.2 * Math.sin(performance.now() / 260 + m.x)) : 1.18;
    m.body.scale.set(2 - s, s, 2 - s);
  } else if (m.type === 'patota') {
    m.g.rotation.z = Math.sin(m.walk * 1.5) * 0.12 * Math.min(1, Math.hypot(m.vx, m.vz));
  } else {
    m.g.rotation.z = Math.sin(performance.now() / 160 + m.x) * 0.03;
  }
  if (m.y < -10) removeMob(m);
}
// peixinho: nada dentro d'agua e vira quando encontra a margem
function updateFish(m, dt, dxp, dzp) {
  const scared = m.panic > 0 && Math.hypot(dxp, dzp) < 8;
  if (m.t <= 0) { m.heading = Math.random() * 6.28; m.t = 1.2 + Math.random() * 2.5; m.ty = m.y + (Math.random() - 0.5) * 1.6; }
  if (scared) m.heading = Math.atan2(-dxp, -dzp);
  const sp = scared ? 2.6 : 0.8;
  const nx = m.x + Math.sin(m.heading) * sp * dt, nz = m.z + Math.cos(m.heading) * sp * dt;
  const wy = Math.floor(m.y + 0.15);
  if (getBlock(Math.floor(nx), wy, Math.floor(nz)) === WATER && getBlock(Math.floor(nx), wy + 1, Math.floor(nz)) === WATER) { m.x = nx; m.z = nz; }
  else { m.heading += 1.6 + Math.random() * 1.5; m.t = 0.8; }
  const ty = m.ty === undefined ? m.y : m.ty;
  const ny = m.y + Math.sign(ty - m.y) * Math.min(Math.abs(ty - m.y), 0.5 * dt);
  if (getBlock(Math.floor(m.x), Math.floor(ny + 0.15), Math.floor(m.z)) === WATER && getBlock(Math.floor(m.x), Math.floor(ny + 0.5), Math.floor(m.z)) === WATER) m.y = ny;
  m.g.position.set(m.x, m.y, m.z);
  m.g.rotation.y = m.heading;
  m.walk += dt * (scared ? 18 : 8);
  if (m.legs[0]) m.legs[0].rotation.y = Math.sin(m.walk) * 0.5;
}
// borboleta: voa baixo durante o dia
function updateButterfly(m, dt) {
  if (m.t <= 0) { m.heading += (Math.random() - 0.5) * 2.4; m.t = 0.4 + Math.random() * 1.2; }
  const nx = m.x + Math.sin(m.heading) * 1.3 * dt, nz = m.z + Math.cos(m.heading) * 1.3 * dt;
  if (solidAt(Math.floor(nx), Math.floor(m.y + 0.1), Math.floor(nz))) { m.heading += 2; m.y += 2 * dt; }
  else { m.x = nx; m.z = nz; }
  const g = groundAt(Math.floor(m.x), Math.floor(m.z));
  const ty = (g ? g.y + 1 : m.y) + 1.2 + Math.sin(performance.now() / 700 + m.x) * 0.5;
  m.y += (ty - m.y) * Math.min(1, dt * 1.5);
  m.g.position.set(m.x, m.y, m.z);
  m.g.rotation.y = m.heading;
  const f = Math.sin(performance.now() / 45 + m.z) * 0.9;
  if (m.legs[0]) { m.legs[0].rotation.z = f; m.legs[1].rotation.z = -f; }
}
function updateMobs(dt) {
  if (dt <= 0) return;
  spawnTimer -= dt;
  if (spawnTimer <= 0) { spawnTimer = 1.4; trySpawn(); }
  for (let i = mobs.length - 1; i >= 0; i--) {
    const m = mobs[i];
    const d = Math.hypot(m.x - player.x, m.z - player.z);
    if (d > 75 || (m.type === 'sombrinho' && sunDir.y > 0.2) || (m.type === 'borboleta' && sunDir.y < 0.02)) {
      if (m.type === 'sombrinho' && d < 60) spawnColorParticles(m.x, m.y + 1, m.z, MOBS.sombrinho.color);
      removeMob(m); continue;
    }
    if (d < RD * CS + 8) updateMob(m, Math.min(dt, 0.05));
  }
}
function spawnColorParticles(x, y, z, c) {
  const k = 'c' + c.join();
  const mk = pmats[k] || (pmats[k] = new THREE.MeshLambertMaterial({ color: new THREE.Color(c[0] / 255, c[1] / 255, c[2] / 255) }));
  for (let i = 0; i < 12; i++) {
    const m = new THREE.Mesh(pgeo, mk);
    m.position.set(x + (Math.random() - 0.5) * 0.6, y + (Math.random() - 0.5) * 0.6, z + (Math.random() - 0.5) * 0.6);
    scene.add(m);
    particles.push({ m, vx: (Math.random() - 0.5) * 4, vy: Math.random() * 4 + 1, vz: (Math.random() - 0.5) * 4, life: 0.8 });
  }
}
function mobUnderCrosshair(reach) {
  const o = camera.position, d = new THREE.Vector3(0, 0, -1).applyQuaternion(camera.quaternion);
  let best = null;
  for (const m of mobs) {
    const cx = m.x - o.x, cy = m.y + m.h / 2 - o.y, cz = m.z - o.z;
    const R = Math.max(m.r + 0.15, m.h * 0.42);
    const tca = cx * d.x + cy * d.y + cz * d.z;
    if (tca < 0) continue;
    const d2 = cx * cx + cy * cy + cz * cz - tca * tca;
    if (d2 > R * R) continue;
    const t = tca - Math.sqrt(R * R - d2);
    if (t <= reach && (!best || t < best.t)) best = { m, t };
  }
  return best;
}
function hitMob(m) {
  const dx = -Math.sin(player.yaw), dz = -Math.cos(player.yaw);
  m.vx = dx * 7; m.vz = dz * 7; m.vy = 5; m.onGround = false; m.panic = 3.5; m.hp--;
  spawnColorParticles(m.x, m.y + m.h / 2, m.z, MOBS[m.type].color);
  sfx('break');
  if (m.hp <= 0) { spawnColorParticles(m.x, m.y + m.h / 2, m.z, MOBS[m.type].color); removeMob(m); }
}

// vagalumes: pontinhos de luz que aparecem a noite
const FF = 70;
const ffPos = new Float32Array(FF * 3), ffBase = new Float32Array(FF * 3), ffPh = new Float32Array(FF);
const ffGeo = new THREE.BufferGeometry();
ffGeo.setAttribute('position', new THREE.BufferAttribute(ffPos, 3));
const ffMat = new THREE.PointsMaterial({ color: 0xe2ff7a, size: 5, sizeAttenuation: false, fog: false, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending });
const fireflies = new THREE.Points(ffGeo, ffMat); fireflies.frustumCulled = false; scene.add(fireflies);
function ffRespawn(i) {
  ffBase[i * 3] = player.x + (Math.random() - 0.5) * 40;
  ffBase[i * 3 + 1] = player.y + 0.5 + Math.random() * 5;
  ffBase[i * 3 + 2] = player.z + (Math.random() - 0.5) * 40;
  ffPh[i] = Math.random() * 6.28;
}
for (let i = 0; i < FF; i++) ffRespawn(i);
function updateFireflies(t) {
  const night = Math.max(0, Math.min(1, (0.1 - sunDir.y) * 4));
  ffMat.opacity = night * 0.9;
  fireflies.visible = night > 0.01;
  if (!fireflies.visible) return;
  for (let i = 0; i < FF; i++) {
    if (Math.hypot(ffBase[i * 3] - player.x, ffBase[i * 3 + 2] - player.z) > 24) ffRespawn(i);
    ffPos[i * 3] = ffBase[i * 3] + Math.sin(t + ffPh[i]) * 1.2;
    ffPos[i * 3 + 1] = ffBase[i * 3 + 1] + Math.sin(t * 1.3 + ffPh[i] * 2) * 0.6;
    ffPos[i * 3 + 2] = ffBase[i * 3 + 2] + Math.cos(t * 0.9 + ffPh[i]) * 1.2;
  }
  ffGeo.attributes.position.needsUpdate = true;
}

// ---------------------------------------------------------------- nuvens (blocos brancos que derivam com o vento)
const CLOUD_Y = 84, CLOUD_CELL = 12, CLOUD_THICK = 4, CLOUD_R = 22;
const cloudMat = new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, opacity: 0.88, fog: false, depthWrite: false });
let cloudMesh = null, cloudKey = '', cloudWind = 0;
function cloudAt(k, j) { return fbm(k / 3.2 + 300, j / 3.2 + 300, 3) > 0.04; }
function buildClouds(pi, pj, wCell) {
  const P = [], C = [], I = [];
  const quad = (a, b, c, d, shade) => {
    const n = P.length / 3;
    P.push(...a, ...b, ...c, ...d);
    for (let i = 0; i < 4; i++) C.push(shade, shade, shade);
    I.push(n, n + 1, n + 2, n, n + 2, n + 3);
  };
  const has = (i, j) => cloudAt(i - wCell, j);
  for (let j = pj - CLOUD_R; j <= pj + CLOUD_R; j++) for (let i = pi - CLOUD_R; i <= pi + CLOUD_R; i++) {
    if (!has(i, j)) continue;
    const x0 = i * CLOUD_CELL, x1 = x0 + CLOUD_CELL, z0 = j * CLOUD_CELL, z1 = z0 + CLOUD_CELL;
    const y0 = CLOUD_Y, y1 = CLOUD_Y + CLOUD_THICK;
    quad([x0, y1, z0], [x0, y1, z1], [x1, y1, z1], [x1, y1, z0], 1.0);
    quad([x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], 0.72);
    if (!has(i - 1, j)) quad([x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0], 0.86);
    if (!has(i + 1, j)) quad([x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1], 0.86);
    if (!has(i, j - 1)) quad([x1, y0, z0], [x0, y0, z0], [x0, y1, z0], [x1, y1, z0], 0.8);
    if (!has(i, j + 1)) quad([x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1], 0.8);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(P), 3));
  g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(C), 3));
  g.setIndex(I);
  g.computeBoundingSphere();
  if (cloudMesh) { scene.remove(cloudMesh); cloudMesh.geometry.dispose(); }
  cloudMesh = new THREE.Mesh(g, cloudMat);
  cloudMesh.renderOrder = 2; cloudMesh.frustumCulled = false;
  scene.add(cloudMesh);
}
const cloudCol = new THREE.Color(), cloudNight = new THREE.Color(0x2b3452);
function updateClouds(dt) {
  cloudWind += dt * 1.6;
  const wCell = Math.floor(cloudWind / CLOUD_CELL), frac = cloudWind - wCell * CLOUD_CELL;
  const pi = Math.floor((player.x - frac) / CLOUD_CELL), pj = Math.floor(player.z / CLOUD_CELL);
  const k = pi + ',' + pj + ',' + wCell;
  if (k !== cloudKey) { cloudKey = k; buildClouds(pi, pj, wCell); }
  cloudMesh.position.x = frac;
  const day = THREE.MathUtils.smoothstep(sunDir.y, -0.12, 0.22);
  const dusk = Math.max(0, 1 - Math.abs(sunDir.y) / 0.3) * 0.45;
  cloudCol.copy(cloudNight).lerp(tmpCloudDay, day).lerp(cDusk, dusk);
  cloudMat.color.copy(cloudCol);
}
const tmpCloudDay = new THREE.Color(0xffffff);

// ---------------------------------------------------------------- loop
const coordsEl = document.getElementById('coords'), fpsEl = document.getElementById('fps'), modeEl = document.getElementById('mode');
const waterEl = document.getElementById('water');
let last = performance.now(), fpsAcc = 0, fpsN = 0;

function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (now - last) / 1000); last = now;
  fpsAcc += dt; fpsN++;
  if (fpsAcc > 0.5) { fpsEl.textContent = Math.round(fpsN / fpsAcc) + ' FPS'; fpsAcc = 0; fpsN = 0; }

  if (active()) {
    const steps = Math.ceil(dt / (1 / 60));
    for (let i = 0; i < steps; i++) physics(dt / steps);
    if (fallback) {
      if (keys.ArrowLeft) player.yaw += 2 * dt;
      if (keys.ArrowRight) player.yaw -= 2 * dt;
      if (keys.ArrowUp) player.pitch = Math.min(1.55, player.pitch + 1.5 * dt);
      if (keys.ArrowDown) player.pitch = Math.max(-1.55, player.pitch - 1.5 * dt);
    }
  }
  updateChunks(2, 2);
  updateParticles(dt);
  updateMobs(playing ? dt : 0);
  updateFireflies(now / 1000);
  updateClouds(playing ? dt : dt * 0.3);

  camera.position.set(player.x, player.y + EYE, player.z);
  camera.rotation.set(player.pitch, player.yaw, 0);
  camera.updateMatrixWorld();

  const uw = getBlock(Math.floor(camera.position.x), Math.floor(camera.position.y), Math.floor(camera.position.z)) === WATER;
  if (uw !== underwater) { underwater = uw; waterEl.style.display = uw ? 'block' : 'none'; setFog(); }

  if (active()) {
    target = raycast(6);
    if (target) { hl.visible = true; hl.position.set(target.x + 0.5, target.y + 0.5, target.z + 0.5); }
    else hl.visible = false;
    if (locked) {
      if (mouseL && (holdL -= dt) <= 0) { doBreak(); holdL = 0.2; }
      if (mouseR && (holdR -= dt) <= 0) { doPlace(); holdR = 0.25; }
    }
  } else hl.visible = false;

  updateSky(playing ? dt : dt * 0.3);

  if (nameTimer > 0 && (nameTimer -= dt) <= 0) nameEl.style.opacity = 0;
  coordsEl.textContent = 'X ' + player.x.toFixed(1) + '  Y ' + player.y.toFixed(1) + '  Z ' + player.z.toFixed(1);
  modeEl.textContent = player.fly ? 'Voando' : (player.inWater ? 'Nadando' : '');
  renderer.render(scene, camera);
}

// ---------------------------------------------------------------- inicio
function preload(r) {
  const pcx = Math.floor(player.x) >> 4, pcz = Math.floor(player.z) >> 4;
  for (let dz = -r - 1; dz <= r + 1; dz++) for (let dx = -r - 1; dx <= r + 1; dx++) if (!chunks.has(key(pcx + dx, pcz + dz))) genChunk(pcx + dx, pcz + dz);
  for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) { const c = chunks.get(key(pcx + dx, pcz + dz)); if (c && !c.meshed) remesh(c); }
}
function init() {
  if (save && save.player) {
    Object.assign(player, save.player);
    player.y += 0.05;
  } else {
    const s = findSpawn();
    player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = s[1] + 2;
  }
  setFog();
  preload(2);
  last = performance.now();
  requestAnimationFrame(frame);
  loadingEl.style.display = 'none';
}
// permite que testes automatizados abram o jogo sem clique
window.__blocoverso = { player, startPlay, getBlock, setBlock, chunks, mobs, addMob, setTime: t => { timeOfDay = t; } };
setTimeout(init, 30);
})();
