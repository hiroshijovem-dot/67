(() => {
'use strict';

// ---------------------------------------------------------------- constantes
const CS = 16, CH = 64, SEA = 22;
const AIR = 0, GRASS = 1, DIRT = 2, STONE = 3, SAND = 4, LOG = 5, LEAVES = 6,
      PLANKS = 7, WATER = 8, BRICK = 9, SNOW = 10, GLASS = 11, LAVA = 12, SANDW = 13, LAMP = 14, MOONDUST = 15, MOONROCK = 16;
const ALGA = 17, TBLUE = 18, TPINK = 19, TYELLOW = 20, TGREEN = 21;
const COAL_ORE = 23, IRON_ORE = 25, GOLD_ORE = 26, DIAMOND_ORE = 27, CACTUS = 28, PINE = 29;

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
  [LAVA]:   { name: 'Lava',    tiles: [14, 14, 14] },
  [SANDW]:  { name: 'Areia molhada', tiles: [15, 15, 15] },
  [LAMP]:   { name: 'Lanterna', tiles: [16, 16, 16] },
  [MOONDUST]: { name: 'Pó lunar', tiles: [17, 17, 17] },
  [MOONROCK]: { name: 'Rocha lunar', tiles: [18, 18, 18] },
  [ALGA]:    { name: 'Alga', tiles: [24, 24, 24] },
  [TBLUE]:   { name: 'Parede azul', tiles: [19, 19, 19] },
  [TPINK]:   { name: 'Parede rosa', tiles: [20, 20, 20] },
  [TYELLOW]: { name: 'Parede amarela', tiles: [21, 21, 21] },
  [TGREEN]:  { name: 'Parede verde', tiles: [22, 22, 22] },
  [COAL_ORE]: { name: 'Minério de carvão', tiles: [23, 23, 23] },
  [IRON_ORE]: { name: 'Minério de ferro', tiles: [25, 25, 25] },
  [GOLD_ORE]: { name: 'Minério de ouro', tiles: [26, 26, 26] },
  [DIAMOND_ORE]: { name: 'Diamante', tiles: [27, 27, 27] },
  [CACTUS]:  { name: 'Cacto', tiles: [29, 28, 28] },
  [PINE]:    { name: 'Folhas de pinheiro', tiles: [30, 30, 30] },
};
let HOTBAR = [GRASS, DIRT, STONE, SAND, LOG, PLANKS, BRICK, GLASS, LEAVES, LAMP];
// itens do inventario (ordem da grade); a barra de blocos e a copia do jogador
const INV_ORDER = [GRASS, DIRT, STONE, SAND, SNOW, LOG, LEAVES, PINE, CACTUS, PLANKS, BRICK, GLASS, LAMP,
  COAL_ORE, IRON_ORE, GOLD_ORE, DIAMOND_ORE, TBLUE, TPINK, TYELLOW, TGREEN, ALGA, MOONDUST, MOONROCK];
const isOpaque = id => id !== AIR && id !== WATER && id !== GLASS && id !== ALGA;
const isSolid = id => id !== AIR && id !== WATER && id !== LAVA && id !== ALGA;

// ---------------------------------------------------------------- estado salvo
const SAVE_KEY = 'blocoverso-v2';
let save = null;
try { save = JSON.parse(localStorage.getItem(SAVE_KEY) || 'null'); } catch (e) { save = null; }
let SEED = (save && save.seed) || (Math.random() * 1e9 | 0);
let DIM = save && save.dim === 'moon' ? 'moon' : 'earth';
const dimEdits = {
  earth: (save && ((save.dimEdits && save.dimEdits.earth) || save.edits)) || {},
  moon: (save && save.dimEdits && save.dimEdits.moon) || {},
};
let edits = dimEdits[DIM];
const dimPos = (save && save.dimPos) || {};
let saveDirty = false;
if (save && Array.isArray(save.hot) && save.hot.length === HOTBAR.length && save.hot.every(id => BLOCKS[id])) HOTBAR = save.hot.slice();
// inventario: quantidade de cada bloco; comeca com um estoque inicial (salvo depois)
let inv = {};
if (save && save.inv) { for (const k in save.inv) inv[+k] = save.inv[k]; }
else for (const id of HOTBAR) inv[id] = 64;
let invOpen = false;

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
function hash3(x, y, z) { return hash2(Math.imul(x, 73856093) ^ Math.imul(z, 19349663), y + 1013); }
function n3(x, y, z) {
  const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
  let fx = x - xi, fy = y - yi, fz = z - zi;
  fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz);
  const l = (a, b, t) => a + (b - a) * t;
  return l(
    l(l(hash3(xi, yi, zi), hash3(xi + 1, yi, zi), fx), l(hash3(xi, yi + 1, zi), hash3(xi + 1, yi + 1, zi), fx), fy),
    l(l(hash3(xi, yi, zi + 1), hash3(xi + 1, yi, zi + 1), fx), l(hash3(xi, yi + 1, zi + 1), hash3(xi + 1, yi + 1, zi + 1), fx), fy), fz);
}
// cavernas: tuneis sinuosos (duas superficies de ruido que se cruzam) + salas grandes no fundo
function isCave(x, y, z) {
  const a = n3(x * 0.04, y * 0.065, z * 0.04) - 0.5;
  const b = n3(x * 0.04 + 57.3, y * 0.065 + 31.7, z * 0.04 + 91.1) - 0.5;
  if (a * a + b * b < 0.0045) return true;
  return y < 30 && n3(x * 0.028 + 200, y * 0.05, z * 0.028 + 200) > 0.7;
}
const LAVA_Y = 7;
function riverX(z) { return 110 * fbm(z / 150 + 400, 3.7, 2); }
function moonH(x, z) {
  let h = 30 + fbm(x / 60 + 900, z / 60 + 900, 4) * 5 + fbm(x / 14 + 40, z / 14 + 40, 2) * 1.5;
  const cs = 36, ci = Math.floor(x / cs), cj = Math.floor(z / cs);
  for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) {
    const i = ci + a, j = cj + b;
    if (hash2(i * 73 + 5, j * 91 + 17) > 0.55) continue;
    const rr = 4 + hash2(i * 3 + 1, j * 5 + 9) * 7;
    const px = (i + hash2(i * 7 + 2, j * 3 + 1)) * cs, pz = (j + hash2(i * 5 + 3, j * 11 + 4)) * cs;
    const d = Math.hypot(x - px, z - pz);
    if (d < rr) h -= (1 - (d / rr) * (d / rr)) * 5;
    else if (d < rr * 1.25) h += (1 - (d - rr) / (rr * 0.25)) * 1.2;
  }
  return Math.max(6, Math.min(CH - 8, Math.floor(h)));
}
// continente: a costa e uma curva com ruido ao redor do centro do mundo (raio medio CONT_R)
const CONT_R = 430;
function coastR(x, z) {
  const d = Math.hypot(x, z) || 1, c = x / d, s = z / d;
  return CONT_R + 95 * fbm(c * 1.2 + 31, s * 1.2 + 17, 4) + 35 * fbm(c * 3.4 + 5, s * 3.4 + 9, 3);
}
// distancia aproximada para dentro da costa: positivo = terra, negativo = mar
function coastDist(x, z) { return coastR(x, z) - Math.hypot(x, z); }
function heightAt(x, z) {
  const s = coastDist(x, z);
  let h;
  if (s < 0) {                                       // mar: o fundo desce suave a partir da praia
    h = SEA + 0.5 + Math.max(-12, s * 0.3) + fbm(x / 60 + 300, z / 60 + 300, 2) * 1.2;
  } else if (s < 10) {                               // borda: so essa faixa e praia de areia
    h = SEA + 0.5 + s * 0.27 + fbm(x / 20 + 7, z / 20 + 7, 2) * 0.5;
  } else {                                           // interior: planicies, colinas e montanhas
    const inl = Math.min(1, (s - 10) / 50);
    h = SEA + 4.5 + inl * 12 + fbm(x / 150, z / 150, 3) * 14 * inl + fbm(x / 45 + 100, z / 45 + 100, 4) * 6 * inl;
    h += Math.max(0, fbm(x / 90 + 500, z / 90 + 500, 3) - 0.12) * 62 * inl;
    h = Math.max(SEA + 4.5, h);
  }
  const rd = Math.abs(x - riverX(z));
  // varzea: perto do rio o chao baixa para quase o nivel das pontes (sem barranco alto nas margens)
  if (rd < 22 && h > SEA + 4) { const w = Math.max(0, Math.min(1, (22 - rd) / 12)); h += (SEA + 4 - h) * w; }
  if (rd < 9) { const t = Math.max(0, Math.min(1, (rd - 3.5) / 5)); h = (SEA - 3) + (h - (SEA - 3)) * t; }
  return Math.max(3, Math.min(CH - 4, Math.floor(h)));
}
function treeHash(x, z) { return hash2(x * 7 + 13, z * 7 + 91); }
function treeAt(x, z) { return treeHash(x, z) < 0.0085; }
function palmAt(x, z) { return hash2(x * 11 + 5, z * 13 + 71) < 0.014; }
function surfaceBlock(h, bio) {
  if (h <= SEA + 3) return SAND;
  if (bio === BIO_DESERT) return SAND;
  if (bio === BIO_SNOW || h >= 50) return SNOW;
  if (h >= 40) return STONE;
  return GRASS;
}
// biomas: clima por ruido de temperatura e umidade (a praia continua igual, em qualquer lugar)
const BIO_PLAINS = 0, BIO_FOREST = 1, BIO_DESERT = 2, BIO_SNOW = 3;
const BIO_NAME = ['Planície', 'Floresta', 'Deserto', 'Neve'];
function biomeAt(x, z) {
  if (coastDist(x, z) < 10) return BIO_PLAINS;
  const t = fbm(x / 240 + 700, z / 240 + 700, 3), u = fbm(x / 210 + 1300, z / 210 + 1300, 3);
  if (t < -0.3) return BIO_SNOW;
  if (t > 0.16 && u < 0) return BIO_DESERT;
  if (u > 0.1) return BIO_FOREST;
  return BIO_PLAINS;
}
// chance de uma arvore nascer em cada bioma (o deserto nao tem arvores)
const TREE_CHANCE = [0.0085, 0.05, 0, 0.012];
// minerios: veios pequenos dentro da pedra (carvao e comum; diamante so bem fundo)
const ORES = [[COAL_ORE, 0.5, 2, 58, 2.1], [IRON_ORE, 0.38, 2, 40, 1.9], [GOLD_ORE, 0.16, 2, 22, 1.6], [DIAMOND_ORE, 0.07, 2, 12, 1.3]];
const ORE_CELL = 8;
function oreAt(x, y, z) {
  const cx = Math.floor(x / ORE_CELL), cy = Math.floor(y / ORE_CELL), cz = Math.floor(z / ORE_CELL);
  for (let k = 0; k < ORES.length; k++) {
    const o = ORES[k];
    if (y < o[2] || y > o[3]) continue;
    if (hash2(cx * 131 + k * 7 + cy * 17, cz * 151 + k * 3 + 9) >= o[1]) continue;   // esta celula tem veio?
    const ox = cx * ORE_CELL + 1 + hash2(cx * 41 + k, cz * 37 + cy) * (ORE_CELL - 2);
    const oy = cy * ORE_CELL + 1 + hash2(cx * 43 + cy + k * 3, cz * 47 + 7) * (ORE_CELL - 2);
    const oz = cz * ORE_CELL + 1 + hash2(cx * 53 + 5, cz * 59 + cy * 2 + k) * (ORE_CELL - 2);
    const dx = x - ox, dy = (y - oy) * 1.2, dz = z - oz;
    if (dx * dx + dy * dy + dz * dz < o[4] * o[4]) return o[0];
  }
  return 0;
}

// ---------------------------------------------------------------- atlas de texturas (pixel art gerada)
const TILE = 16, ACOLS = 8, AROWS = 4;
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
    const T = Math.PI * 2 / 16;
    const s = Math.sin((2 * x + y) * T) * 0.5 + Math.cos((3 * y - x) * T) * 0.5;
    if (r() < 0.035) return [175, 228, 255, 205];
    return [38 + s * 14, 122 + s * 18, 202 + s * 16, 188];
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
  paint(15, (x, y, r) => { const c = jit([178, 160, 112], r, 8); return r() < 0.07 ? sh(c, 0.8) : c; });
  paint(14, (x, y, r) => {
    const b = Math.sin(x * 1.3 + y * 0.7) + Math.cos(y * 1.5 - x * 0.9) + Math.sin((x + y) * 0.8);
    if (b > 1.5) return jit([120, 32, 10], r, 10);
    if (b < -1.2) return jit([255, 214, 70], r, 14);
    return jit([238, 108, 22], r, 22);
  });
  paint(16, (x, y, r) => {
    const edge = x === 0 || y === 0 || x === 15 || y === 15;
    if (edge) return [120, 92, 40];
    if (Math.abs(x - 7.5) < 3 && Math.abs(y - 7.5) < 3) return jit([255, 250, 214], r, 6);
    return jit([255, 200, 100], r, 12);
  });
  paint(17, (x, y, r) => { const c = jit([156, 156, 162], r, 10); return r() < 0.05 ? [215, 215, 222] : c; });
  paint(18, (x, y, r) => {
    const blob = Math.sin(x * 1.3 + y * 0.8) + Math.cos(y * 1.7 - x * 0.5);
    const c = jit([112, 112, 120], r, 12);
    return blob > 1.2 ? sh(c, 0.78) : (blob < -1.1 ? sh(c, 1.18) : c);
  });
  paint(13, (x, y, r) => {
    const e = x === 0 || y === 0 || x === 15 || y === 15;
    if (e) return [200, 230, 245, 230];
    if ((x === y && x > 2 && x < 7) || (x === y + 1 && x > 3 && x < 7)) return [255, 255, 255, 170];
    return [190, 225, 245, 38];
  });
  // paredes pintadas das casas da favela
  const plaster = c => (x, y, r) => {
    const v = jit(c, r, 7);
    return y % 8 === 7 ? sh(v, 0.9) : v;
  };
  paint(19, plaster([64, 128, 196]));
  paint(20, plaster([232, 120, 164]));
  paint(21, plaster([242, 204, 74]));
  paint(22, plaster([96, 178, 102]));
  // minerios: pedra com pintas coloridas em grupos pequenos
  const ore = (dotC) => (x, y, r) => {
    const c = jit([126, 126, 132], r, 12);
    const cluster = hash2((x >> 1) * 7 + 11, (y >> 1) * 5 + 3) > 0.7 && r() < 0.8;
    return cluster ? jit(dotC, r, 14) : c;
  };
  paint(23, ore([34, 34, 40]));
  paint(25, ore([206, 160, 120]));
  paint(26, ore([250, 206, 60]));
  paint(27, ore([110, 232, 236]));
  // cacto: lados verdes com nervuras e espinhos claros; topo mais claro
  paint(28, (x, y, r) => {
    if ((x === 0 || x === 15 || y % 5 === 2) && r() < 0.2) return [235, 235, 215];
    const rib = x % 4 === 1 ? 1.12 : (x % 4 === 2 ? 1.0 : 0.86);
    return sh(jit([62, 134, 60], r, 10), rib);
  });
  paint(29, (x, y, r) => {
    const d = Math.hypot(x - 7.5, y - 7.5);
    return d > 6 ? sh(jit([48, 110, 48], r, 8), 0.8) : jit([84, 160, 70], r, 10);
  });
  // folhas de pinheiro: verde escuro com pontinhos de neve
  paint(30, (x, y, r) => (r() < 0.12 ? jit([226, 236, 242], r, 6) : sh(jit([30, 78, 66], r, 14), r() < 0.5 ? 0.85 : 1.05)));
  // alga: fios verdes com fundo transparente
  paint(24, (x, y, r) => {
    const onStalk = x === 3 || x === 8 || x === 12;
    const leaf = (x === 5 || x === 10) && y > 6 && y < 13;
    if (!(onStalk || leaf) || r() < 0.1) return [0, 0, 0, 0];
    const c = jit([54, 150, 66], r, 22);
    return [c[0], c[1], c[2], 255];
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
const waterU = { uWind: { value: 0 }, uTime: { value: 0 }, uT: { value: new THREE.Vector4((9 % ACOLS) / ACOLS, 1 - (Math.floor(9 / ACOLS) + 1) / AROWS, 1 / ACOLS, 1 / AROWS) } };
const matWater = new THREE.MeshLambertMaterial({ map: atlasTex, vertexColors: true, transparent: true, opacity: 0.84, depthWrite: false });
matWater.onBeforeCompile = sh => {
  sh.uniforms.uTime = waterU.uTime; sh.uniforms.uT = waterU.uT;
  sh.vertexShader = 'uniform float uTime;\nattribute float foam;\nvarying float vFoam;\n' + sh.vertexShader.replace('#include <begin_vertex>', `
    vec3 transformed = vec3(position);
    vFoam = foam;
    if (normal.y > 0.5) {
      transformed.y += 0.035 * sin(position.x * 1.7 + uTime * 1.6) + 0.03 * sin(position.z * 1.3 + uTime * 1.2) + 0.02 * sin((position.x + position.z) * 3.1 + uTime * 2.3);
    }`);
  sh.fragmentShader = 'uniform float uTime;\nuniform vec4 uT;\nvarying float vFoam;\n' + sh.fragmentShader
    .replace('#include <map_fragment>', `
    vec2 loc = (vUv - uT.xy) / uT.zw;
    vec2 q = fract(loc + vec2(uTime * 0.035, uTime * 0.022) + 0.035 * vec2(sin(loc.y * 6.2832 + uTime * 0.9), cos(loc.x * 6.2832 + uTime * 0.7)));
    vec2 uv2 = uT.xy + clamp(q, 0.004, 0.996) * uT.zw;
    vec4 texelColor = texture2D(map, uv2);
    vec2 gq = floor(q * 16.0) + floor(uTime * 1.3);
    float sp = step(0.965, fract(sin(dot(gq, vec2(12.9898, 78.233))) * 43758.5453));
    texelColor.rgb += sp * 0.28;
    diffuseColor *= texelColor;`)
    .replace('#include <color_fragment>', `#include <color_fragment>
    float fo = clamp(vFoam, 0.0, 1.0) * (0.7 + 0.3 * sin(uTime * 1.8 + vUv.x * 40.0));
    diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.96, 0.99, 1.0), fo);
    diffuseColor.a = mix(diffuseColor.a, 0.92, fo);`);
};

// algas: planos cruzados que balancam quando a agua se mexe (usa o atributo foam como altura)
const matAlga = new THREE.MeshLambertMaterial({ map: atlasTex, vertexColors: true, side: THREE.DoubleSide, alphaTest: 0.5 });
matAlga.onBeforeCompile = sh => {
  sh.uniforms.uTime = waterU.uTime;
  sh.uniforms.uWind = waterU.uWind;
  sh.vertexShader = 'uniform float uTime;\nuniform float uWind;\nattribute float foam;\n' + sh.vertexShader.replace('#include <begin_vertex>', `
    vec3 transformed = vec3(position);
    transformed.x += foam * (0.05 + 0.1 * uWind) * sin(uTime * 1.6 + position.x * 2.3 + position.z * 1.7);
    transformed.z += foam * (0.04 + 0.08 * uWind) * cos(uTime * 1.25 + position.z * 2.1);`);
};

// ceu: sol, lua, estrelas
const sky = new THREE.Group(); scene.add(sky);
function skyPlane(color, size) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(size, size),
    new THREE.MeshBasicMaterial({ color, fog: false, depthWrite: false }));
  m.renderOrder = -10; sky.add(m); return m;
}
const sunMesh = skyPlane(0xfff1a8, 46), moonMesh = skyPlane(0xdfe6ff, 30);
function moonSpriteTex() {
  const c = document.createElement('canvas'); c.width = c.height = 32;
  const g = c.getContext('2d'), img = g.createImageData(32, 32);
  const craters = [[10, 11, 4], [21, 9, 3], [18, 21, 5], [8, 22, 3], [24, 17, 2.2], [14, 5, 2]];
  for (let y = 0; y < 32; y++) for (let x = 0; x < 32; x++) {
    const dx = x - 15.5, dy = y - 15.5, d = Math.hypot(dx, dy);
    const o = (y * 32 + x) * 4;
    if (d > 15) { img.data[o + 3] = 0; continue; }
    let v = 222 + (hash2(x * 5 + 1, y * 7 + 3) - 0.5) * 16 - d * 0.9;
    for (const [cx, cy, cr] of craters) {
      const e = Math.hypot(x - cx, y - cy) / cr;
      if (e < 1) v -= 34 * (1 - e * e * 0.6); else if (e < 1.25) v += 10;
    }
    img.data[o] = v; img.data[o + 1] = v + 2; img.data[o + 2] = v + 10; img.data[o + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  const t = new THREE.CanvasTexture(c);
  t.magFilter = THREE.NearestFilter; t.minFilter = THREE.NearestFilter; t.generateMipmaps = false;
  return t;
}
moonMesh.material = new THREE.MeshBasicMaterial({ map: moonSpriteTex(), transparent: true, fog: false, depthWrite: false });
const MOON_DIR = new THREE.Vector3(0.55, 0.42, -0.72).normalize();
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
const skyEarth = new THREE.Mesh(new THREE.SphereGeometry(34, 32, 24), new THREE.MeshBasicMaterial({ map: planetTexture('earth'), fog: false, depthWrite: false }));
skyEarth.renderOrder = -10; skyEarth.visible = false; sky.add(skyEarth);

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
  if (DIM === 'moon') return genMoonChunk(cx, cz);
  const data = new Uint8Array(CS * CH * CS);
  const bx = cx * CS, bz = cz * CS;
  let maxY = 0;
  const bioArr = new Uint8Array(CS * CS);
  for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    const h = heightAt(bx + x, bz + z);
    const bio = biomeAt(bx + x, bz + z);
    bioArr[z * CS + x] = bio;
    const top = surfaceBlock(h, bio);
    for (let y = 0; y <= h; y++) {
      let id = STONE;
      if (y === h) id = (top === SAND && h <= SEA + 1) ? SANDW : top;
      else if (y >= h - 3) id = (top === SAND) ? SAND : (top === GRASS ? DIRT : (top === SNOW ? STONE : STONE));
      data[cidx(x, y, z)] = id;
    }
    for (let y = 3; y <= h - 3; y++) if (isCave(bx + x, y, bz + z)) data[cidx(x, y, z)] = y <= LAVA_Y ? LAVA : AIR;
    // minerios dentro da pedra (abaixo do chao e acima do fundo)
    for (let y = 3; y <= Math.min(60, h - 4); y++) { const i = cidx(x, y, z); if (data[i] === STONE) { const o = oreAt(bx + x, y, bz + z); if (o) data[i] = o; } }
    for (let y = h + 1; y <= SEA; y++) data[cidx(x, y, z)] = WATER;
    // algas no fundo: manchas de plantas presas na areia
    if (h < SEA - 1 && vnoise((bx + x) * 0.09 + 300, (bz + z) * 0.09 + 300) > 0.52 && hash2(bx + x + 911, bz + z + 37) < 0.45) {
      const hg = 1 + Math.floor(hash2(bx + x * 3, bz + z * 5) * 3);
      for (let y = h + 1; y <= Math.min(SEA - 1, h + hg); y++) data[cidx(x, y, z)] = ALGA;
    }
    maxY = Math.max(maxY, h, h < SEA ? SEA : 0);
  }
  // arvores (deterministicas, atravessam bordas de chunk)
  for (let tz = bz - 2; tz < bz + CS + 2; tz++) for (let tx = bx - 2; tx < bx + CS + 2; tx++) {
    if (treeHash(tx, tz) >= 0.05) continue;
    const tbio = biomeAt(tx, tz);
    if (!(treeHash(tx, tz) < TREE_CHANCE[tbio])) continue;
    const gh = heightAt(tx, tz);
    if (surfaceBlock(gh, tbio) !== (tbio === BIO_SNOW ? SNOW : GRASS)) continue;
    const pine = tbio === BIO_SNOW;
    const th = (pine ? 6 : tbio === BIO_FOREST ? 5 : 4) + Math.floor(hash2(tx, tz + 5) * 2);
    const set = (x, y, z, id, force) => {
      const lx = x - bx, lz = z - bz;
      if (lx < 0 || lx >= CS || lz < 0 || lz >= CS || y >= CH) return;
      const i = cidx(lx, y, lz);
      if (force || data[i] === AIR) { data[i] = id; if (y > maxY) maxY = y; }
    };
    for (let y = gh + 1; y <= gh + th; y++) set(tx, y, tz, LOG, true);
    if (pine) {   // pinheiro: copa em camadas que afunilam ate o topo
      for (let ly = gh + th + 1; ly >= gh + 2; ly--) {
        const k = gh + th + 1 - ly;
        const r = k === 0 ? 0 : Math.min(3, 1 + Math.floor((k - 1) / 2));
        for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) {
          if (Math.abs(dx) === r && Math.abs(dz) === r && r > 1 && hash2(tx + dx * 31, tz + dz * 17 + ly) < 0.5) continue;
          set(tx + dx, ly, tz + dz, PINE, false);
        }
      }
      continue;
    }
    for (let ly = gh + th - 2; ly <= gh + th + 1; ly++) {
      const r = ly >= gh + th ? 1 : 2;
      for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) {
        if (Math.abs(dx) === r && Math.abs(dz) === r && (r === 2 || ly === gh + th + 1) && hash2(tx + dx * 31, tz + dz * 17 + ly) < 0.6) continue;
        if (dx === 0 && dz === 0 && ly <= gh + th) continue;
        set(tx + dx, ly, tz + dz, LEAVES, false);
      }
    }
  }
  // cactos no deserto: colunas verdes de 2 a 4 blocos sobre a areia seca
  for (let tz = bz; tz < bz + CS; tz++) for (let tx = bx; tx < bx + CS; tx++) {
    if (hash2(tx * 5 + 3, tz * 9 + 1) > 0.012 || bioArr[(tz - bz) * CS + (tx - bx)] !== BIO_DESERT) continue;
    const gh = heightAt(tx, tz);
    if (gh < SEA + 4) continue;
    const hc = 2 + Math.floor(hash2(tx + 7, tz + 2) * 3);
    for (let y = gh + 1; y <= gh + hc; y++) data[cidx(tx - bx, y, tz - bz)] = CACTUS;
    maxY = Math.max(maxY, gh + hc);
  }
  // palmeiras nas praias (copa se estende ate 4 blocos, entao olha uma margem maior)
  for (let tz = bz - 6; tz < bz + CS + 6; tz++) for (let tx = bx - 6; tx < bx + CS + 6; tx++) {
    if (!palmAt(tx, tz)) continue;
    const gh = heightAt(tx, tz);
    if (gh < SEA + 2 || gh > SEA + 3) continue;
    const set = (x, y, z, id, force) => {
      const lx = x - bx, lz = z - bz;
      if (lx < 0 || lx >= CS || lz < 0 || lz >= CS || y >= CH) return;
      const i = cidx(lx, y, lz);
      if (force || data[i] === AIR) { data[i] = id; if (y > maxY) maxY = y; }
    };
    const hh = 5 + Math.floor(hash2(tx + 3, tz) * 3);
    const lean = Math.floor(hash2(tx, tz + 9) * 4), ldx = [1, -1, 0, 0][lean], ldz = [0, 0, 1, -1][lean];
    let px = tx, pz = tz, py = gh;
    for (let i = 1; i <= hh; i++) { py = gh + i; if (i > 2 && i % 2 === 1) { px += ldx; pz += ldz; } set(px, py, pz, LOG, true); }
    set(px, py + 1, pz, LEAVES, false);
    const yoff = [1, 1, 0, -1];
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) for (let k = 1; k <= 4; k++) set(px + dx * k, py + yoff[k - 1], pz + dz * k, LEAVES, false);
    for (const [dx, dz] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) { set(px + dx, py, pz + dz, LEAVES, false); set(px + dx * 2, py - 1, pz + dz * 2, LEAVES, false); }
  }
  maxY = Math.max(maxY, placeFavelas(data, bx, bz), placeBridges(data, bx, bz));
  // edicoes do jogador
  const e = edits[key(cx, cz)];
  if (e) for (const k in e) { const i = +k; data[i] = e[k]; const y = Math.floor(i / (CS * CS)); if (e[k] && y > maxY) maxY = y; }
  const ch = { cx, cz, data, maxY, bio: bioArr, mesh: null, tmesh: null, wmesh: null, meshed: false };
  chunks.set(key(cx, cz), ch);
  return ch;
}

// ---------------------------------------------------------------- favelas, pontes e lua
const FAV_Z = 64, FAV_P = 8, FAV_N = 7;      // zona de favela 64x64, lotes com passo 8, grade 7x7
const BR_STEP = 120, BR_OFF = 60, DECK = SEA + 1;
const favCache = new Map(), bridgeCache = new Map();

// zona de favela: lotes de casas empilhadas, passarelas entre telhados e roupas penduradas; so entram as casas
// a uns 15 segundos andando da praia (FAV_BAND, 52 a 80 blocos para dentro)
const FAV_BAND = [52, 80];
function favelaZone(zx, zz) {
  const k = zx + ',' + zz;
  if (favCache.has(k)) return favCache.get(k);
  let out = null;
  if (hash2(zx * 37 + 11, zz * 53 + 7) < 0.8) {
    const sd = coastDist(zx * FAV_Z + FAV_Z / 2, zz * FAV_Z + FAV_Z / 2);
    if (sd > FAV_BAND[0] - 30 && sd < FAV_BAND[1] + 30) out = favelaLots(zx, zz);
  }
  favCache.set(k, out);
  return out;
}
function favelaLots(zx, zz) {
  const grid = [], lots = [], links = [];
  const X0 = zx * FAV_Z + 3, Z0 = zz * FAV_Z + 3;
  for (let i = 0; i < FAV_N; i++) {
    grid.push([]);
    for (let j = 0; j < FAV_N; j++) {
      grid[i].push(null);
      if (hash2(zx * 131 + i * 17 + 3, zz * 97 + j * 29 + 5) < 0.2) continue;   // lote vazio (quintal)
      const ox = X0 + i * FAV_P + Math.floor(hash2(zx * 7 + i * 3, zz * 11 + j) * 2);
      const oz = Z0 + j * FAV_P + Math.floor(hash2(zx * 5 + j, zz * 13 + i * 7) * 2);
      const w = 4 + Math.floor(hash2(ox + 1, oz * 3) * 3), d = 4 + Math.floor(hash2(ox * 5, oz + 2) * 3);
      let hmin = 999, hmax = -999;
      for (const [px, pz] of [[ox, oz], [ox + w - 1, oz], [ox, oz + d - 1], [ox + w - 1, oz + d - 1], [ox + (w >> 1), oz + (d >> 1)]]) {
        const h = heightAt(px, pz); hmin = Math.min(hmin, h); hmax = Math.max(hmax, h);
      }
      if (hmin < SEA + 1 || hmax - hmin > 9) continue;
      const sd = coastDist(ox + (w >> 1), oz + (d >> 1));
      if (sd < FAV_BAND[0] || sd > FAV_BAND[1]) continue;   // so a ~15 s andando da praia
      const pick = hash2(ox * 3 + 1, oz * 5 + 2);
      const wall = pick < 0.18 ? PLANKS : pick < 0.3 ? TBLUE : pick < 0.42 ? TPINK : pick < 0.54 ? TYELLOW
        : pick < 0.64 ? TGREEN : pick < 0.82 ? BRICK : STONE;
      const lot = {
        i, j, ox, oz, w, d, base: hmax, fl: 1 + Math.floor(hash2(ox + 5, oz + 3) * 3), wall,
        roof: hash2(ox + 8, oz + 2) < 0.5 ? BRICK : PLANKS, door: Math.floor(hash2(ox + 5, oz + 7) * (w - 2)),
        tank: hash2(ox + 13, oz + 1) < 0.35, lamp: hash2(ox + 2, oz + 11) < 0.5,
      };
      lot.top = hmax + lot.fl * 3;
      lots.push(lot); grid[i][j] = lot;
    }
  }
  // passarelas: ligam telhados de casas vizinhas que tem a mesma altura
  for (let i = 0; i < FAV_N; i++) for (let j = 0; j < FAV_N; j++) {
    const A = grid[i][j];
    if (!A) continue;
    for (const [di, dj] of [[1, 0], [0, 1]]) {
      const B = grid[i + di] && grid[i + di][j + dj];
      if (!B || B.top !== A.top || hash2(A.ox * 7 + di * 5, A.oz * 3 + dj * 9) < 0.45) continue;
      if (di) {
        const g = B.ox - (A.ox + A.w), zlo = Math.max(A.oz, B.oz), zhi = Math.min(A.oz + A.d, B.oz + B.d) - 1;
        if (g >= 1 && g <= 4 && zhi >= zlo) links.push({ alongX: true, a: A.ox + A.w, b: B.ox - 1, c: zlo + ((zhi - zlo) >> 1), y: A.top + 1 });
      } else {
        const g = B.oz - (A.oz + A.d), xlo = Math.max(A.ox, B.ox), xhi = Math.min(A.ox + A.w, B.ox + B.w) - 1;
        if (g >= 1 && g <= 4 && xhi >= xlo) links.push({ alongX: false, a: A.oz + A.d, b: B.oz - 1, c: xlo + ((xhi - xlo) >> 1), y: A.top + 1 });
      }
    }
  }
  return { lots, links };
}
function placeFavelas(data, bx, bz) {
  let maxTop = 0;
  const put = (lx, y, lz, id) => {
    if (lx < 0 || lx >= CS || lz < 0 || lz >= CS || y < 0 || y >= CH) return;
    data[cidx(lx, y, lz)] = id;
  };
  for (let zz = Math.floor(bz / FAV_Z); zz <= Math.floor((bz + CS - 1) / FAV_Z); zz++)
  for (let zx = Math.floor(bx / FAV_Z); zx <= Math.floor((bx + CS - 1) / FAV_Z); zx++) {
    const Z = favelaZone(zx, zz);
    if (!Z) continue;
    for (const L of Z.lots) {
      if (L.ox + L.w <= bx || L.ox >= bx + CS || L.oz + L.d <= bz || L.oz >= bz + CS) continue;
      for (let dz = 0; dz < L.d; dz++) for (let dx = 0; dx < L.w; dx++) {
        const gx = L.ox + dx, gz = L.oz + dz, lx = gx - bx, lz = gz - bz;
        if (lx < 0 || lx >= CS || lz < 0 || lz >= CS) continue;
        const ht = heightAt(gx, gz);
        const perim = dx === 0 || dz === 0 || dx === L.w - 1 || dz === L.d - 1;
        const corner = (dx === 0 || dx === L.w - 1) && (dz === 0 || dz === L.d - 1);
        for (let y = L.base + 1; y <= Math.max(ht, L.top + 2); y++) put(lx, y, lz, AIR);
        for (let y = ht + 1; y <= L.base; y++) put(lx, y, lz, STONE);
        for (let rel = 1; rel <= L.fl * 3; rel++) {
          const f = Math.floor((rel - 1) / 3), r3 = (rel - 1) % 3;     // andar e altura dentro do andar
          let id = AIR;
          if (perim) {
            id = L.wall;
            if (r3 === 1 && !corner && (dx + dz) % 2 === 1) id = GLASS;                  // janelas
            if (dz === 0 && dx === L.door + 1 && f === 0) id = r3 === 2 ? LAMP : AIR;   // porta com luz em cima
          } else if (r3 === 2 && f < L.fl - 1) id = PLANKS;                             // laje entre andares
          else if (r3 === 1 && dx === 1 && dz === 1) id = LAMP;                         // luz interna
          put(lx, L.base + rel, lz, id);
        }
        put(lx, L.top + 1, lz, L.roof);
        if (dx === 1 && dz === 1 && L.tank) put(lx, L.top + 2, lz, STONE);             // caixa d'agua
        if (dx === L.w - 2 && dz === L.d - 2 && L.lamp) put(lx, L.top + 2, lz, LAMP);  // luz no telhado
        maxTop = Math.max(maxTop, L.top + 2);
      }
    }
    for (const P of Z.links) {
      for (let t = P.a; t <= P.b; t++) {
        const gx = P.alongX ? t : P.c, gz = P.alongX ? P.c : t;
        const lx = gx - bx, lz = gz - bz;
        if (lx < 0 || lx >= CS || lz < 0 || lz >= CS) continue;
        const ht = heightAt(gx, gz);
        for (let y = P.y + 1; y <= Math.max(ht, P.y + 1); y++) put(lx, y, lz, AIR);
        for (let y = ht + 1; y < P.y; y++) put(lx, y, lz, STONE);
        put(lx, P.y, lz, PLANKS);
        if ((t - P.a) % 3 === 1) put(lx, P.y + 1, lz, LAMP);
        else if ((t - P.a) % 3 === 2) put(lx, P.y - 1, lz, (t + P.c) % 2 ? TPINK : TBLUE);   // roupa no varal
      }
      maxTop = Math.max(maxTop, P.y + 1);
    }
  }
  return maxTop;
}
// ponte de madeira: tabuleiro sobre o rio; nas margens ele sobe 1 bloco por coluna ate o nivel do chao
function riverBridge(bzN) {
  if (bridgeCache.has(bzN)) return bridgeCache.get(bzN);
  const rx = Math.round(riverX(bzN));
  const nb = [heightAt(rx - 13, bzN), heightAt(rx + 13, bzN)];
  const ok = hash2(bzN * 3 + 1, 9) < 0.8 && heightAt(rx, bzN) < SEA && nb.every(h => Math.abs(h - DECK) <= 8) && coastDist(rx, bzN) > 14;
  const v = ok ? { rx, nb } : null;
  bridgeCache.set(bzN, v);
  return v;
}
function placeBridges(data, bx, bz) {
  let used = 0;
  for (let lz = 0; lz < CS; lz++) for (let lx = 0; lx < CS; lx++) {
    const gx = bx + lx, gz = bz + lz;
    const bzN = Math.round((gz - BR_OFF) / BR_STEP) * BR_STEP + BR_OFF;
    if (Math.abs(gz - bzN) > 1) continue;
    const info = riverBridge(bzN);
    if (!info) continue;
    const rise = info.nb[gx >= info.rx ? 1 : 0] - DECK;     // desnivel ate a margem deste lado
    const dxr = Math.abs(gx - info.rx);
    if (dxr > 12 + Math.abs(rise)) continue;
    // perto do rio o tabuleiro fica reto; depois sobe no maximo 1 bloco por coluna ate a altura da margem
    const T = dxr < 9 ? DECK : DECK + Math.sign(rise) * Math.min(Math.abs(rise), dxr - 8);
    const ht = heightAt(gx, gz);
    for (let y = T + 1; y <= Math.max(ht, T + 1); y++) data[cidx(lx, y, lz)] = AIR;
    for (let y = ht + 1; y < T; y++) data[cidx(lx, y, lz)] = y <= SEA ? WATER : STONE;
    data[cidx(lx, T, lz)] = PLANKS;
    used = Math.max(used, T);
    if (dxr === 6 && gz !== bzN) {
      for (let y = SEA - 2; y < DECK; y++) { const i = cidx(lx, y, lz); if (data[i] === AIR || data[i] === WATER) data[i] = LOG; }
    }
  }
  return used;
}
function genMoonChunk(cx, cz) {
  const data = new Uint8Array(CS * CH * CS);
  const bx = cx * CS, bz = cz * CS;
  let maxY = 0;
  for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    const h = moonH(bx + x, bz + z);
    for (let y = 0; y <= h; y++) data[cidx(x, y, z)] = y === h ? MOONDUST : MOONROCK;
    maxY = Math.max(maxY, h);
  }
  const e = edits[key(cx, cz)];
  if (e) for (const k in e) { const i = +k; data[i] = e[k]; const y = Math.floor(i / (CS * CS)); if (e[k] && y > maxY) maxY = y; }
  const ch = { cx, cz, data, maxY, mesh: null, tmesh: null, wmesh: null, meshed: false };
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

function newBuf() { return { p: [], n: [], u: [], c: [], i: [], f: [] }; }
function buildMesh(ch) {
  const O = newBuf(), T = newBuf(), W = newBuf(), A = newBuf();
  const { data, cx, cz } = ch;
  const bx = cx * CS, bz = cz * CS;
  const get = (x, y, z) => {
    if (x >= 0 && x < CS && z >= 0 && z < CS && y >= 0 && y < CH) return data[cidx(x, y, z)];
    return getBlock(bx + x, y, bz + z);
  };
  const top = Math.min(CH - 1, ch.maxY + 1);
  const lamps = [];
  for (let li = 0; li < data.length; li++) if (data[li] === LAMP) lamps.push([li % CS, Math.floor(li / (CS * CS)), Math.floor((li % (CS * CS)) / CS)]);
  const wetCache = new Map();
  const wetOf = (x, z) => {
    const k = z * CS + x;
    let v = wetCache.get(k);
    if (v === undefined) {
      let best = 49;
      for (let dz = -6; dz <= 6; dz++) for (let dx = -6; dx <= 6; dx++) {
        const d2 = dx * dx + dz * dz;
        if (d2 < best && getBlock(bx + x + dx, SEA, bz + z + dz) === WATER) best = d2;
      }
      v = Math.sqrt(best); wetCache.set(k, v);
    }
    return v;
  };
  // altura da cobertura de cada coluna: o que fica abaixo dela recebe menos luz do ceu
  const colTop = new Int16Array(CS * CS);
  for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    let yy = top; while (yy > 0 && !isOpaque(data[cidx(x, yy, z)])) yy--;
    colTop[z * CS + x] = yy + 1;
  }
  for (let y = 0; y <= top; y++) for (let z = 0; z < CS; z++) for (let x = 0; x < CS; x++) {
    const id = data[cidx(x, y, z)];
    if (!id) continue;
    if (id === ALGA) { // dois planos cruzados por bloco; a altura (0 a 1) define o quanto a alga balanca
      const tile = 24, tu0 = (tile % ACOLS) / ACOLS, tv0 = 1 - (Math.floor(tile / ACOLS) + 1) / AROWS;
      const wx = bx + x, wz = bz + z, shade = 0.8 + hash2(wx * 3 + 1, wz * 5 + 7) * 0.3;   // mesma cor no talo inteiro
      let sb = y; while (sb > 0 && get(x, sb - 1, z) === ALGA) sb--;                       // base do talo
      for (const q of [[0, 0, 1, 1], [1, 0, 0, 1]]) {
        const base = A.p.length / 3;
        const verts = [[q[0], 0, q[1], 0, 0], [q[2], 0, q[3], 1, 0], [q[0], 1, q[1], 0, 1], [q[2], 1, q[3], 1, 1]];
        for (const [px, py, pz, u, v] of verts) {
          A.p.push(wx + px, y + py, wz + pz);
          A.n.push(0, 1, 0);
          A.u.push(tu0 + (u * (1 - 0.0016) + 0.0008) / ACOLS, tv0 + (v * (1 - 0.0016) + 0.0008) / AROWS);
          A.c.push(shade, shade * 1.05, shade * 0.95);
          A.f.push(y - sb + py);   // altura contada a partir da base: o balanco e continuo entre blocos
        }
        A.i.push(base, base + 1, base + 3, base, base + 3, base + 2);
      }
      continue;
    }
    const opaque = isOpaque(id);
    const B = opaque ? O : (id === WATER ? W : T);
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
      let sky = 1, glow = 0, lamp = 0;
      if (opaque && id !== LAVA) {
        const fy = y + f.n[1];
        const fx = Math.max(0, Math.min(15, x + f.n[0])), fz = Math.max(0, Math.min(15, z + f.n[2]));
        const ct = colTop[fz * CS + fx];
        if (fy < ct) sky = Math.max(0.22, 1 - (ct - fy) * 0.16);
        for (const L of lamps) {
          const dl = Math.hypot(L[0] - (x + f.n[0]), L[1] - (y + f.n[1]), L[2] - (z + f.n[2]));
          if (dl < 3.5) lamp = Math.max(lamp, 1 - dl / 3.5);
        }
        if (y <= 12) {
          const ox = x + f.n[0], oy = y + f.n[1], oz = z + f.n[2];
          for (let dy = -2; dy <= 2; dy++) for (let dz = -2; dz <= 2; dz++) for (let dx = -2; dx <= 2; dx++) {
            if (get(ox + dx, oy + dy, oz + dz) === LAVA) glow = Math.max(glow, 1 - Math.sqrt(dx * dx + dy * dy + dz * dz) / 3.2);
          }
        }
      }
      let wDepth = 0;
      if (id === WATER) { let yy = y - 1; wDepth = 1; while (yy >= 0 && wDepth < 10 && get(x, yy, z) === WATER) { wDepth++; yy--; } }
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
        if (id === WATER) {
          let foam = 0;
          if (f.slot === 0) {
            const o = f.ao[k];
            const a1 = isOpaque(get(x + o[0][0], y, z + o[0][2])) ? 1 : 0;
            const a2 = isOpaque(get(x + o[1][0], y, z + o[1][2])) ? 1 : 0;
            const a3 = isOpaque(get(x + o[2][0], y, z + o[2][2])) ? 1 : 0;
            foam = Math.min(1, (a1 + a2 + a3) * 0.65);
          }
          const dd = Math.min(1, wDepth / 8), sh2 = f.slot === 0 ? 1 : 0.82;
          B.c.push((0.66 - 0.36 * dd) * sh2, (1.04 - 0.52 * dd) * sh2, (0.98 - 0.08 * dd) * sh2);
          B.f.push(foam);
        } else if (id === LAVA) B.c.push(1.3, 1.2, 1.1);
        else if (id === LAMP) B.c.push(1.25, 1.12, 0.8);
        else {
          const c = f.sh * AOB[ao];
          let tr = 1, tg = 1, tb = 1;
          if (id === GRASS && f.slot === 0 && ch.bio && ch.bio[z * CS + x] === BIO_FOREST) { tr = 0.72; tg = 0.94; tb = 0.7; }
          if (id === SAND || id === SANDW) {
            const t = Math.min(1, wetOf(x, z) / 6), sm = t * t * (3 - 2 * t);
            tr = 0.42 + 0.61 * sm; tg = 0.38 + 0.62 * sm; tb = 0.32 + 0.5 * sm;
          }
          B.c.push(c * sky * tr + glow * 0.9 + lamp * 1.0, c * sky * tg + glow * 0.38 + lamp * 0.85, c * sky * tb + glow * 0.08 + lamp * 0.45);
        }
      }
      if (aoArr[0] + aoArr[3] > aoArr[1] + aoArr[2]) B.i.push(base, base + 1, base + 3, base, base + 3, base + 2);
      else B.i.push(base, base + 1, base + 2, base + 2, base + 1, base + 3);
    }
  }
  return [O, T, W, A];
}
function toMesh(B, mat, order) {
  if (!B.i.length) return null;
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(B.p), 3));
  g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(B.n), 3));
  g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(B.u), 2));
  g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(B.c), 3));
  if (B.f.length) g.setAttribute('foam', new THREE.BufferAttribute(new Float32Array(B.f), 1));
  g.setIndex(new THREE.BufferAttribute(new Uint32Array(B.i), 1));
  g.computeBoundingSphere();
  const m = new THREE.Mesh(g, mat);
  m.renderOrder = order;
  return m;
}
function remesh(ch) {
  const keys = ['mesh', 'tmesh', 'wmesh', 'amesh'];
  for (const k of keys) if (ch[k]) { scene.remove(ch[k]); ch[k].geometry.dispose(); ch[k] = null; }
  const [O, T, W, A] = buildMesh(ch);
  ch.mesh = toMesh(O, matOpaque, 0);
  ch.tmesh = toMesh(T, matTrans, 1);
  ch.wmesh = toMesh(W, matWater, 1);
  ch.amesh = toMesh(A, matAlga, 0);
  for (const k of keys) if (ch[k]) scene.add(ch[k]);
  ch.meshed = true;
}
function disposeChunk(ch) {
  for (const k of ['mesh', 'tmesh', 'wmesh', 'amesh']) if (ch[k]) { scene.remove(ch[k]); ch[k].geometry.dispose(); }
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
// degrau automatico: sobe 1 bloco ao andar contra uma borda baixa (rampas de pontes, casas da favela)
function canStep(x, z) {
  return player.onGround && !player.fly && !player.inWater && !collides(x, player.y + 1, z);
}
function treeNear(x, z, r) {
  for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) if (treeAt(x + dx, z + dz)) return true;
  return false;
}
function palmNear(x, z, r) {
  for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) if (palmAt(x + dx, z + dz)) return true;
  return false;
}
// procura uma praia de areia seca com o mar por perto; devolve tambem o rumo da agua (para olhar para ela)
let spawnCache = null;
function findSpawn() {
  if (spawnCache && spawnCache.seed === SEED) return spawnCache.v;
  // nasce na praia: anda do centro do continente ate a costa, numa direcao sorteada pela semente
  let v = null;
  const ang0 = (SEED % 6283) / 1000, dxA = Math.cos(ang0), dzA = Math.sin(ang0);
  // procura a praia a 6 blocos da costa; se o ruido deixar a areia baixa demais, tenta mais para dentro
  for (const band of [6, 9, 14]) {
    for (let r = 0; r < 900 && !v; r++) {
      const x = Math.round(dxA * r), z = Math.round(dzA * r);
      if (coastDist(x, z) > band) continue;
      const h = heightAt(x, z);
      if (h < SEA + 1) continue;
      let best = null;
      for (let k = 0; k < 16; k++) {
        const aa = k * Math.PI / 8, cx = Math.cos(aa), cz = Math.sin(aa);
        for (let dd = 1; dd <= 14; dd++) {
          if (heightAt(Math.round(x + cx * dd), Math.round(z + cz * dd)) < SEA) { if (!best || dd < best.d) best = { d: dd, dx: cx, dz: cz }; break; }
        }
      }
      if (best) v = [x, h, z, Math.atan2(-best.dx, -best.dz)];
    }
    if (v) break;
  }
  if (!v) v = [0, Math.max(heightAt(0, 0), SEA), 0, 0];
  spawnCache = { seed: SEED, v };
  return v;
}

const keys = {};
let lastSpace = 0;
function physics(dt) {
  const p = player;
  const wasIn = p.inWater;
  const wb = getBlock(Math.floor(p.x), Math.floor(p.y + 0.5), Math.floor(p.z));
  p.inWater = wb === WATER || wb === ALGA;
  if (!wasIn && p.inWater && !p.fly) splash(p.x, p.y, p.z, p.vy < -1.2 ? -p.vy : 2.5);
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
  if (!p.fly && !p.inWater && weather.wind > 0.05) { p.vx += weather.dirX * weather.wind * 2.4 * dt; p.vz += weather.dirZ * weather.wind * 2.4 * dt; }
  if (p.fly) {
    const ty = (keys.Space ? 1 : 0) - ((keys.ShiftLeft || keys.ShiftRight) ? 1 : 0);
    p.vy += (ty * 9 - p.vy) * Math.min(1, dt * 10);
  } else if (p.inWater) {
    p.vy -= 9 * dt;
    if (keys.Space) p.vy += 22 * dt;
    p.vy = Math.max(-3, Math.min(3.2, p.vy));
  } else {
    p.vy -= (DIM === 'moon' ? 6 : 28) * dt;
    if (kite.on && weather.wind > 0.5 && p.vy < -4) p.vy = -4;   // pipa segura no vento forte
    if (p.vy < -40) p.vy = -40;
    if (keys.Space && p.onGround) { p.vy = DIM === 'moon' ? 9.5 : 8.6; p.onGround = false; }
  }
  let nx = p.x + p.vx * dt;
  if (collides(nx, p.y, p.z)) { if (canStep(nx, p.z)) { p.y += 1; p.x = nx; } else p.vx = 0; } else p.x = nx;
  let nz = p.z + p.vz * dt;
  if (collides(p.x, p.y, nz)) { if (canStep(p.x, nz)) { p.y += 1; p.z = nz; } else p.vz = 0; } else p.z = nz;
  let ny = p.y + p.vy * dt;
  if (collides(p.x, ny, p.z)) {
    if (p.vy < 0) p.onGround = true;
    p.vy = 0;
  } else { p.y = ny; p.onGround = false; }
  if (p.fly && p.onGround) p.fly = false;
  if (getBlock(Math.floor(p.x), Math.floor(p.y + 0.2), Math.floor(p.z)) === LAVA ||
      getBlock(Math.floor(p.x), Math.floor(p.y + 1.0), Math.floor(p.z)) === LAVA) burn();
  if (p.y < -20) respawn();
}
function burn() {
  player.fly = false; respawn();
  nameEl.textContent = 'Você caiu na lava! Voltou para a superfície.';
  nameEl.style.opacity = 1; nameTimer = 2.6;
  sfx('break');
}
function respawn() {
  if (DIM === 'moon') { player.x = 8.5; player.z = 8.5; player.y = moonH(8, 8) + 3; player.vx = player.vy = player.vz = 0; return; }
  const s = findSpawn();
  player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = s[1] + 3; player.vx = player.vy = player.vz = 0;
  if (s[3] !== undefined) { player.yaw = s[3]; player.pitch = -0.12; }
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
    p.vy -= (p.g === undefined ? 16 : p.g) * dt; p.life -= dt;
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
    if (kind === 'splash') {
      const len = Math.floor(actx2.sampleRate * 0.4), buf = actx2.createBuffer(1, len, actx2.sampleRate), d = buf.getChannelData(0);
      for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, 2);
      const s = actx2.createBufferSource(), f = actx2.createBiquadFilter();
      f.type = 'highpass'; f.frequency.value = 900;
      s.buffer = buf; s.connect(f); f.connect(g);
      g.gain.setValueAtTime(0.28, t); s.start(t);
    } else if (kind === 'break') {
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

// ---------------------------------------------------------------- respingos
const rings = [];
const dropGeo = new THREE.BoxGeometry(0.09, 0.09, 0.09), ringGeo = new THREE.RingGeometry(0.25, 0.36, 28);
const dropMat = new THREE.MeshBasicMaterial({ color: 0xe8f8ff });
const foamMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
const bubbleGeo = new THREE.SphereGeometry(0.07, 6, 5);
const bubbleMat = new THREE.MeshBasicMaterial({ color: 0xdff6ff, transparent: true, opacity: 0.7 });
let shake = 0, wakeT = 0, bubT = 0;
// topo da agua logo acima de (x, y, z)
function waterTop(x, y, z) {
  const fx = Math.floor(x), fz = Math.floor(z);
  let by = Math.floor(y + 0.5);
  while (by < CH - 2 && getBlock(fx, by + 1, fz) === WATER) by++;
  return by + 0.92;
}
function addRing(x, y, z, s, delay) {
  const ring = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: 0xd6f4ff, transparent: true, opacity: 0.85, depthWrite: false }));
  ring.rotation.x = -Math.PI / 2; ring.position.set(x, y + 0.02, z); ring.visible = false;
  scene.add(ring);
  rings.push({ m: ring, life: -delay, max: 0.7 + Math.min(0.7, s * 0.04) });
}
function bubble(x, y, z) {
  const m = new THREE.Mesh(bubbleGeo, bubbleMat);
  m.position.set(x, y, z); scene.add(m);
  particles.push({ m, vx: (Math.random() - 0.5) * 0.3, vy: 0.4 + Math.random() * 0.4, vz: (Math.random() - 0.5) * 0.3, life: 1.6 + Math.random() * 0.8, g: -1.4 });
}
function splash(x, y, z, strength) {
  const sy = waterTop(x, y, z), s = Math.min(strength, 30);
  // gotas que saltam para os lados
  const n = Math.min(44, 16 + Math.floor(s * 1.4));
  for (let i = 0; i < n; i++) {
    const m = new THREE.Mesh(dropGeo, dropMat);
    m.position.set(x + (Math.random() - 0.5) * 0.6, sy, z + (Math.random() - 0.5) * 0.6);
    scene.add(m);
    const a = Math.random() * Math.PI * 2, sp = (0.7 + Math.random() * 1.8) * (0.45 + s * 0.09);
    particles.push({ m, vx: Math.cos(a) * sp, vy: 1.8 + Math.random() * (1.2 + s * 0.4), vz: Math.sin(a) * sp, life: 0.95 });
  }
  // coluna de espuma branca que sobe e cai
  const nf = Math.min(20, 6 + Math.floor(s * 0.7));
  for (let i = 0; i < nf; i++) {
    const m = new THREE.Mesh(dropGeo, foamMat);
    m.position.set(x + (Math.random() - 0.5) * 0.3, sy, z + (Math.random() - 0.5) * 0.3);
    scene.add(m);
    particles.push({ m, vx: (Math.random() - 0.5) * 0.9, vy: 4.5 + Math.random() * (2.5 + s * 0.3), vz: (Math.random() - 0.5) * 0.9, life: 0.75 + Math.random() * 0.35 });
  }
  // bolhas que sobem do fundo do impacto
  for (let i = 0; i < 6; i++) bubble(x + (Math.random() - 0.5) * 0.8, sy - 1.2 - Math.random() * 1.5, z + (Math.random() - 0.5) * 0.8);
  // aneis em cascata
  for (let i = 0; i < 3; i++) addRing(x, sy, z, s, i * 0.16);
  shake = Math.max(shake, Math.min(0.22, s * 0.01));
  sfx('splash');
}
function updateRings(dt) {
  for (let i = rings.length - 1; i >= 0; i--) {
    const r = rings[i];
    r.life += dt;
    if (r.life < 0) continue;
    r.m.visible = true;
    const t = r.life / r.max;
    if (t >= 1) { scene.remove(r.m); r.m.material.dispose(); rings.splice(i, 1); continue; }
    r.m.scale.setScalar(0.6 + t * 4.2);
    r.m.material.opacity = 0.85 * (1 - t);
  }
}
// marcas na agua: ondinhas ao andar e bolhas quando a cabeca esta submersa
function waterFX(dt) {
  const p = player;
  if (!p.inWater || p.fly) return;
  wakeT -= dt; bubT -= dt;
  const sp = Math.hypot(p.vx, p.vz);
  if (wakeT <= 0 && sp > 1.2) {
    wakeT = 0.32;
    addRing(p.x, waterTop(p.x, p.y, p.z), p.z, 0.5, 0);
  }
  if (bubT <= 0 && getBlock(Math.floor(p.x), Math.floor(p.y + EYE), Math.floor(p.z)) === WATER) {
    bubT = 0.45 + Math.random() * 0.4;
    bubble(p.x + (Math.random() - 0.5) * 0.4, p.y + EYE - 0.1, p.z + (Math.random() - 0.5) * 0.4);
  }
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
const invEl = document.getElementById('inv'), invGrid = document.getElementById('invgrid');
function invCount(id) { return inv[id] || 0; }
function refreshHotbar() {
  hotbarEl.innerHTML = '';
  HOTBAR.forEach((id, i) => {
    const s = document.createElement('div');
    s.className = 'slot' + (i === selected ? ' sel' : '') + (invCount(id) ? '' : ' empty');
    s.appendChild(iconFor(id));
    const n = document.createElement('i'); n.textContent = i + 1; s.appendChild(n);
    const c = document.createElement('b'); c.textContent = invCount(id); s.appendChild(c);
    s.addEventListener('mousedown', e => { e.stopPropagation(); selectSlot(i); });
    hotbarEl.appendChild(s);
  });
}
function updateCounts() {
  [...hotbarEl.children].forEach((el, j) => {
    const n = invCount(HOTBAR[j]);
    el.querySelector('b').textContent = n;
    el.classList.toggle('empty', n === 0);
  });
}
function selectSlot(i) {
  selected = (i + HOTBAR.length) % HOTBAR.length;
  [...hotbarEl.children].forEach((el, j) => el.classList.toggle('sel', j === selected));
  nameEl.textContent = BLOCKS[HOTBAR[selected]].name + ' (' + invCount(HOTBAR[selected]) + ')';
  nameEl.style.opacity = 1; nameTimer = 1.6;
}
function invChanged() { saveDirty = true; updateCounts(); if (invOpen) refreshGrid(); }
function addItem(id, n) { inv[id] = Math.min(999, invCount(id) + (n || 1)); invChanged(); }
function takeItem(id) { if (invCount(id) < 1) return false; inv[id]--; invChanged(); return true; }
function refreshGrid() {
  invGrid.innerHTML = '';
  const ids = new Set(INV_ORDER);
  for (const k in inv) if (inv[k] > 0) ids.add(+k);
  for (const id of ids) {
    if (!BLOCKS[id]) continue;
    const n = invCount(id), s = document.createElement('div');
    s.className = 'islot' + (n ? '' : ' empty');
    s.title = BLOCKS[id].name + (n ? ' · ' + n : ' · esgotado');
    s.appendChild(iconFor(id));
    const c = document.createElement('b'); c.textContent = n; s.appendChild(c);
    s.addEventListener('click', () => { HOTBAR[selected] = id; saveDirty = true; refreshHotbar(); selectSlot(selected); refreshGrid(); });
    invGrid.appendChild(s);
  }
  document.getElementById('invslot').textContent = selected + 1;
}
function openInv() {
  if (!playing || invOpen) return;
  invOpen = true; refreshGrid(); invEl.style.display = 'flex'; hl.visible = false;
  for (const k in keys) keys[k] = false;
  if (document.pointerLockElement) document.exitPointerLock();
}
function closeInv(relock) {
  if (!invOpen) return;
  invOpen = false; invEl.style.display = 'none';
  if (relock && playing && !fallback) { try { const r = canvas.requestPointerLock(); if (r && r.catch) r.catch(() => { fallback = true; }); } catch (e) { fallback = true; } }
}
document.getElementById('invclose').addEventListener('click', () => closeInv(true));
refreshHotbar();
selectSlot(0);

// ---------------------------------------------------------------- entrada
const overlay = document.getElementById('overlay');
const loadingEl = document.getElementById('loading');
let locked = false, fallback = false, playing = false;
const active = () => playing && (locked || fallback) && !cs.on && !invOpen;

function setPlaying(on) {
  playing = on;
  if (!on) updateMenu();
  overlay.style.display = on ? 'none' : 'flex';
  if (!on) for (const k in keys) keys[k] = false;
}
function startPlay() {
  fallback = false; hasPlayed = true;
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
  if (cs.on || cs.starting || invOpen) return;
  if (locked) fallback = false;
  else if (playing && !fallback) setPlaying(false);
});
document.addEventListener('pointerlockerror', () => { fallback = true; });
document.getElementById('newworld').addEventListener('click', () => {
  SEED = (Math.random() * 1e9 | 0); dimEdits.earth = edits = {}; dimPos.earth = null; favCache.clear(); bridgeCache.clear();
  if (DIM !== 'earth') { DIM = 'earth'; ascent = 0; }
  applyDimUI();
  for (const ch of Array.from(chunks.values())) disposeChunk(ch);
  clearMobs();
  lastPcx = 1e9; saveDirty = true;
  const s = findSpawn();
  player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = s[1] + 3; player.vx = player.vy = player.vz = 0;
  player.fly = false; player.yaw = s[3] || 0; player.pitch = -0.12;
  preload(2); saveNow(); updateMenu();
});

document.addEventListener('keydown', e => {
  if (cs.on) { if (['Space', 'Enter', 'Escape'].includes(e.code)) { e.preventDefault(); skipCutscene(); } return; }
  if (invOpen) {
    if (e.code === 'KeyE') { e.preventDefault(); closeInv(true); }
    else if (e.code === 'Escape') { e.preventDefault(); closeInv(false); setPlaying(false); }
    return;
  }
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
  if (e.code === 'KeyE') { openInv(); return; }
  if (e.code === 'KeyG') { cycleWeather(); return; }
  if (e.code === 'KeyK') { toggleKite(); return; }
  if (e.code === 'KeyM') { settings.sound = muted; applySettings(true); }
  if (e.code === 'KeyB' && DIM === 'moon') { switchDim('earth'); nameEl.textContent = 'De volta à Terra!'; nameEl.style.opacity = 1; nameTimer = 2.4; }
  if (e.code.startsWith('Digit')) { const n = +e.code.slice(5); if (n >= 0 && n <= 9) selectSlot(n === 0 ? 9 : n - 1); }
});
document.addEventListener('keyup', e => { keys[e.code] = false; });
window.addEventListener('blur', () => { for (const k in keys) keys[k] = false; });
document.addEventListener('wheel', e => { if (active()) selectSlot(selected + (e.deltaY > 0 ? 1 : -1)); }, { passive: true });
document.addEventListener('contextmenu', e => e.preventDefault());

let LOOK = 0.0022;
// ---- opcoes e menu
const SET_KEY = 'blocoverso-settings';
const settings = Object.assign({ rd: 6, fov: 72, sens: 1, sound: true }, (() => { try { return JSON.parse(localStorage.getItem(SET_KEY) || '{}'); } catch (e) { return {}; } })());
const byId = id => document.getElementById(id);
function applySettings(store) {
  RD = settings.rd; buildOffsets(); lastPcx = 1e9; setFog();
  camera.fov = settings.fov; camera.updateProjectionMatrix();
  LOOK = 0.0022 * settings.sens; muted = !settings.sound;
  byId('dist').value = String(settings.rd);
  byId('fov').value = settings.fov; byId('fovv').textContent = settings.fov + '°';
  byId('sens').value = settings.sens; byId('sensv').textContent = Number(settings.sens).toFixed(1) + '×';
  byId('sound').checked = settings.sound;
  if (store) { try { localStorage.setItem(SET_KEY, JSON.stringify(settings)); } catch (e) { /* sem armazenamento */ } }
}
byId('dist').addEventListener('change', e => { settings.rd = +e.target.value; applySettings(true); });
byId('fov').addEventListener('input', e => { settings.fov = +e.target.value; applySettings(true); });
byId('sens').addEventListener('input', e => { settings.sens = +e.target.value; applySettings(true); });
byId('sound').addEventListener('change', e => { settings.sound = e.target.checked; applySettings(true); });
const TIPS = [
  'Voe bem alto por um minuto… a Lua guarda uma surpresa.',
  'Cavernas profundas escondem lagos de lava. Cuidado onde pisa!',
  'Palmeiras crescem nas praias e peixinhos nadam no mar.',
  'O clique do meio copia o bloco que você está mirando.',
  'Coloque um bloco sobre a lava para esfriá-la.',
  'Segure o clique para quebrar ou construir sem parar.',
  'Os Sombrinhos só vivem no escuro das cavernas.',
  'Aperte E para abrir o inventário. Quebrar blocos enche, colocar gasta.',
  'Aperte G para mudar o clima: chuva, vento e tempestade.',
  'Com vento forte, aperte K para soltar a pipa: ela segura sua queda.',
  'Diamantes ficam bem fundo, perto do fundo das cavernas.',
];
byId('menuearth').addEventListener('click', () => { switchDim('earth'); startPlay(); });
let hasPlayed = !!save;
function updateMenu() {
  let n = 0; for (const k in edits) n += Object.keys(edits[k]).length;
  byId('worldinfo').textContent = 'Mundo #' + (SEED % 100000) + ' · ' + n + (n === 1 ? ' bloco alterado' : ' blocos alterados');
  byId('play').textContent = hasPlayed ? '▶ Continuar' : '▶ Jogar';
  byId('menutitle').textContent = hasPlayed ? 'Pausado' : 'Bem-vindo';
  byId('tip').textContent = 'Dica: ' + TIPS[Math.floor(Math.random() * TIPS.length)];
  byId('menuearth').style.display = DIM === 'moon' ? 'inline-block' : 'none';
}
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
  addItem(id);
  spawnParticles(x, y, z, id);
  sfx('break');
}
function doPlace() {
  if (!target) return;
  const x = target.x + target.nx, y = target.y + target.ny, z = target.z + target.nz;
  const cur = getBlock(x, y, z);
  if (cur !== AIR && cur !== WATER && cur !== LAVA) return;
  const p = player;
  // nao colocar dentro do proprio corpo
  if (x + 1 > p.x - PW && x < p.x + PW && z + 1 > p.z - PW && z < p.z + PW && y + 1 > p.y && y < p.y + PH) return;
  const id = HOTBAR[selected];
  if (!takeItem(id)) { nameEl.textContent = 'Sem ' + BLOCKS[id].name + ' no inventário'; nameEl.style.opacity = 1; nameTimer = 1.8; return; }
  setBlock(x, y, z, id);
  sfx('place');
}
function doPick() {
  if (!target) return;
  const i = HOTBAR.indexOf(target.id);
  if (i >= 0) selectSlot(i);
  else { HOTBAR[selected] = target.id; saveDirty = true; refreshHotbar(); selectSlot(selected); }
}

// ---------------------------------------------------------------- ciclo dia/noite
const DAY_LEN = 300;
const ETERNAL_DAY = true;
const ASCENT_NEEDED = 60; // segundos voando para cima ate a viagem a Lua
let ascent = 0;
let timeOfDay = 0.25; // 0..1 ; 0.25 = meio-dia (fixo: dia para sempre)
const cSpace = new THREE.Color(0x000006), cDay = new THREE.Color(0x87c5ff), cNight = new THREE.Color(0x060a1c), cDusk = new THREE.Color(0xff8f5a);
const skyCol = new THREE.Color(), tmpC = new THREE.Color();
const sunDir = new THREE.Vector3();
let underwater = false;
function setFog() {
  const far = RD * CS;
  scene.fog.near = underwater ? 0.5 : far * 0.55;
  scene.fog.far = underwater ? 22 : far * 0.98;
}
function updateMoonSky() {
  sky.position.copy(camera.position);
  skyCol.setRGB(0, 0, 0.012);
  scene.background.copy(skyCol); scene.fog.color.copy(skyCol);
  ambient.intensity = 0.5; ambient.color.setRGB(0.75, 0.8, 1);
  sunLight.position.copy(sunDir); sunLight.intensity = 1.05; sunLight.color.set(0xffffff);
  sunMesh.visible = true; sunMesh.position.copy(sunDir).multiplyScalar(300); sunMesh.lookAt(camera.position);
  moonMesh.visible = false;
  skyEarth.visible = true; skyEarth.position.set(-0.35, 0.5, -0.8).normalize().multiplyScalar(300);
  starMat.opacity = 0.9; stars.rotation.z = timeOfDay * Math.PI * 2;
}
function updateSky(dt) {
  if (DIM === 'moon') { updateMoonSky(); return; }
  skyEarth.visible = false;
  if (!ETERNAL_DAY) timeOfDay = (timeOfDay + dt / DAY_LEN) % 1;
  const a = timeOfDay * Math.PI * 2;
  sunDir.set(Math.cos(a) * 0.35, Math.sin(a), Math.cos(a) * 0.93).normalize();
  const elev = sunDir.y;
  const day = THREE.MathUtils.smoothstep(elev, -0.12, 0.22);
  skyCol.copy(cNight).lerp(cDay, day);
  const dusk = Math.max(0, 1 - Math.abs(elev) / 0.3) * 0.65;
  skyCol.lerp(cDusk, dusk);
  skyCol.lerp(cStorm, weather.rain * 0.5);
  if (underwater) skyCol.setRGB(0.1, 0.3, 0.62).multiplyScalar(0.25 + 0.75 * day);
  const spaceF = Math.max(0, Math.min(1, (player.y - 110) / 420));
  if (spaceF > 0) skyCol.lerp(cSpace, spaceF);
  scene.background.copy(skyCol);
  scene.fog.color.copy(skyCol);
  ambient.intensity = (0.3 + 0.42 * day) * (1 - 0.22 * weather.rain);
  ambient.color.setRGB(0.85 + 0.15 * day, 0.9 + 0.1 * day, 1);
  const moonUp = elev < 0;
  sunLight.position.copy(sunDir); if (moonUp) sunLight.position.negate();
  sunLight.intensity = (moonUp ? 0.18 * (1 - day) : 0.25 + 0.55 * day) * (1 - 0.45 * weather.rain);
  sunLight.color.set(moonUp ? 0x8fa2ff : 0xffffff).lerp(cDusk, dusk * 0.5);
  sky.position.copy(camera.position);
  sunMesh.position.copy(sunDir).multiplyScalar(300); sunMesh.lookAt(camera.position);
  moonMesh.position.copy(MOON_DIR).multiplyScalar(300); moonMesh.lookAt(camera.position);
  moonMesh.scale.setScalar(2.3 + 3.2 * Math.min(1, ascent / ASCENT_NEEDED));
  sunMesh.visible = elev > -0.2; moonMesh.visible = true;
  starMat.opacity = Math.max(Math.max(0, 1 - day * 1.6) * 0.9, spaceF);
  stars.rotation.z = timeOfDay * Math.PI * 2;
}

// ---------------------------------------------------------------- salvar
function saveNow() {
  if (!saveDirty) return;
  try {
    dimPos[DIM] = { x: player.x, y: player.y, z: player.z, yaw: player.yaw, pitch: player.pitch };
    localStorage.setItem(SAVE_KEY, JSON.stringify({ seed: SEED, dim: DIM, dimEdits, dimPos, t: timeOfDay, inv, hot: HOTBAR }));
    saveDirty = false;
  } catch (e) { /* armazenamento indisponivel */ }
}
setInterval(() => { saveDirty = true; saveNow(); }, 6000);
document.addEventListener('visibilitychange', () => { saveDirty = true; saveNow(); });

// ---------------------------------------------------------------- criaturas (mobs)
// Lanudo: bicho felpudo e pacifico. Pulinho: gelatina que pula. Sombrinho: duende da noite que persegue e empurra.
const SCHOOL_COLORS = [0xff8c3c, 0x3ca6ff, 0xffd23c, 0xff5fa2, 0x7be07a];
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
function buildMob(type, variant) {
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
    // peixe de frente em +z: cabeca, meio e cauda afilando; barbatanas rentes ao corpo
    const c = variant || 0xff8c3c;
    o.body = new THREE.Group(); g.add(o.body);
    mbox(o.body, 0.16, 0.18, 0.16, c, 0, 0.2, 0.12);                        // cabeca
    mbox(o.body, 0.2, 0.22, 0.2, c, 0, 0.2, -0.04);                          // meio do corpo
    mbox(o.body, 0.12, 0.16, 0.18, c, 0, 0.19, -0.22);                       // traseiro
    mbox(o.body, 0.14, 0.05, 0.36, 0xfff4e0, 0, 0.08, -0.02);                // barriga clara
    mbox(o.body, 0.205, 0.03, 0.14, 0xffffff, 0, 0.2, -0.04);                // faixa branca
    mbox(o.body, 0.02, 0.08, 0.14, c, 0, 0.32, -0.04);                       // barbatana dorsal (fina)
    mbox(o.body, 0.02, 0.1, 0.08, c, -0.1, 0.14, 0.0);                       // barbatanas laterais, rentes
    mbox(o.body, 0.02, 0.1, 0.08, c, 0.1, 0.14, 0.0);
    for (const s of [-1, 1]) {
      mbox(o.body, 0.06, 0.06, 0.02, 0xffffff, s * 0.055, 0.24, 0.205, true);   // olho na frente da cabeca
      mbox(o.body, 0.03, 0.03, 0.02, 0x111111, s * 0.058, 0.24, 0.22, true);    // pupila
    }
    const tail = new THREE.Group(); tail.position.set(0, 0.2, -0.3); o.body.add(tail);
    mbox(tail, 0.02, 0.18, 0.1, c, 0, 0, -0.04);                              // cauda (balanca)
    mbox(tail, 0.02, 0.1, 0.07, 0xfff4e0, 0, 0.06, -0.1);                      // lobo da cauda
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
function addMob(type, x, y, z, variant) {
  const d = MOBS[type], o = buildMob(type, variant);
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
function exposedToSky(m) {
  const g = groundAt(Math.floor(m.x), Math.floor(m.z));
  return !g || m.y + 0.5 > g.y;
}
function caveSpawn() {
  if (mobs.filter(m => m.type === 'sombrinho').length >= 5) return false;
  const a = Math.random() * Math.PI * 2, d = 8 + Math.random() * 26;
  const x = Math.floor(player.x + Math.cos(a) * d), z = Math.floor(player.z + Math.sin(a) * d);
  if (!chunks.has(key(x >> 4, z >> 4))) return false;
  const h = heightAt(x, z);
  for (let t = 0; t < 8; t++) {
    const y = 4 + Math.floor(Math.random() * Math.max(1, h - 9));
    if (getBlock(x, y, z) === AIR && getBlock(x, y + 1, z) === AIR && isSolid(getBlock(x, y - 1, z))) {
      addMob('sombrinho', x + 0.5, y, z + 0.5); return true;
    }
  }
  return false;
}
function isNight() { return sunDir.y < 0.02; }
let spawnTimer = 0;
function trySpawn() {
  if (DIM !== 'earth') return;
  if (Math.random() < 0.5 && caveSpawn()) return;
  const night = isNight();
  const count = t => mobs.filter(m => m.type === t).length;
  const hostile = count('sombrinho'), fish = count('peixinho'), flies = count('borboleta');
  const calm = mobs.length - hostile - fish - flies;
  for (let tries = 0; tries < 8; tries++) {
    const a = Math.random() * Math.PI * 2, d = 14 + Math.random() * 26;
    const x = Math.floor(player.x + Math.cos(a) * d), z = Math.floor(player.z + Math.sin(a) * d);
    // peixes: cardumes de 4 a 8 da mesma cor, em colunas d'agua com pelo menos 3 blocos de fundo
    if (fish < 40 && getBlock(x, SEA, z) === WATER && getBlock(x, SEA - 2, z) === WATER && getBlock(x, SEA - 1, z) === WATER) {
      const sc = { x: x + 0.5, z: z + 0.5, h: Math.random() * 6.28, depth: SEA - 1.2 - Math.random() * 1.2 };
      const n = 4 + Math.floor(Math.random() * 5);
      const colr = SCHOOL_COLORS[Math.floor(Math.random() * SCHOOL_COLORS.length)];
      let first = true;
      for (let k = 0; k < n; k++) {
        const fx = x + Math.floor((Math.random() - 0.5) * 7), fz = z + Math.floor((Math.random() - 0.5) * 7);
        if (getBlock(fx, SEA, fz) !== WATER || getBlock(fx, SEA - 1, fz) !== WATER) continue;
        addMob('peixinho', fx + 0.5, sc.depth, fz + 0.5, colr);
        const m = mobs[mobs.length - 1];
        m.sc = sc; m.leader = first; first = false;
      }
      return;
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
  if (m.y < -10 || getBlock(Math.floor(m.x), Math.floor(m.y + 0.1), Math.floor(m.z)) === LAVA) removeMob(m);
}
// peixinho: nada dentro d'agua e vira quando encontra a margem
function updateFish(m, dt, dxp, dzp) {
  const sc = m.sc || (m.sc = { x: m.x, z: m.z, h: Math.random() * 6.28, depth: m.y });
  const scared = m.panic > 0 && Math.hypot(dxp, dzp) < 8;
  if (m.leader) { // o lider puxa o cardume
    if (m.t <= 0) { sc.h += (Math.random() - 0.5) * 2.2; m.t = 1.5 + Math.random() * 2.5; }
    const nx = sc.x + Math.sin(sc.h) * 0.7 * dt, nz = sc.z + Math.cos(sc.h) * 0.7 * dt;
    if (getBlock(Math.floor(nx), SEA, Math.floor(nz)) === WATER) { sc.x = nx; sc.z = nz; }
    else sc.h += Math.PI * 0.8 + Math.random() * 0.5;
  }
  let want;
  if (scared) want = Math.atan2(-dxp, -dzp);
  else {
    const cx = sc.x - m.x, cz = sc.z - m.z;
    want = Math.hypot(cx, cz) > 2.2 ? Math.atan2(cx, cz) : sc.h + Math.sin(performance.now() / 900 + m.x) * 0.4;
  }
  const diff = Math.atan2(Math.sin(want - m.heading), Math.cos(want - m.heading));
  m.heading += diff * Math.min(1, dt * (scared ? 5 : 2.2));
  const sp = scared ? 2.6 : 0.9;
  const nx = m.x + Math.sin(m.heading) * sp * dt, nz = m.z + Math.cos(m.heading) * sp * dt;
  const wy = Math.floor(m.y);
  if (getBlock(Math.floor(nx), wy, Math.floor(nz)) === WATER && getBlock(Math.floor(nx), wy + 1, Math.floor(nz)) === WATER) { m.x = nx; m.z = nz; }
  else m.heading += Math.PI * 0.6;
  m.y += (sc.depth - m.y) * Math.min(1, dt * 0.8);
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
    if (d > 75 || (m.type === 'sombrinho' && exposedToSky(m)) || (m.type === 'borboleta' && sunDir.y < 0.02)) {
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
  if (DIM !== 'earth') { fireflies.visible = false; return; }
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
  if (DIM !== 'earth') { if (cloudMesh) cloudMesh.visible = false; return; }
  if (cloudMesh) cloudMesh.visible = true;
  cloudWind += dt * (1.6 + 3.2 * weather.wind);
  const wCell = Math.floor(cloudWind / CLOUD_CELL), frac = cloudWind - wCell * CLOUD_CELL;
  const pi = Math.floor((player.x - frac) / CLOUD_CELL), pj = Math.floor(player.z / CLOUD_CELL);
  const k = pi + ',' + pj + ',' + wCell;
  if (k !== cloudKey) { cloudKey = k; buildClouds(pi, pj, wCell); }
  cloudMesh.position.x = frac;
  const day = THREE.MathUtils.smoothstep(sunDir.y, -0.12, 0.22);
  const dusk = Math.max(0, 1 - Math.abs(sunDir.y) / 0.3) * 0.45;
  cloudCol.copy(cloudNight).lerp(tmpCloudDay, day).lerp(cDusk, dusk).lerp(cStormCloud, weather.rain * 0.6);
  cloudMat.color.copy(cloudCol);
}
const tmpCloudDay = new THREE.Color(0xffffff);

// ---------------------------------------------------------------- clima: chuva, vento e folhas voando
const WEATHERS = [
  { name: 'Céu limpo', rain: 0, wind: 0.15 },
  { name: 'Chuva fraca', rain: 0.4, wind: 0.25 },
  { name: 'Chuva forte', rain: 1, wind: 0.55 },
  { name: 'Vento fraco', rain: 0, wind: 0.5 },
  { name: 'Vento forte', rain: 0, wind: 1 },
  { name: 'Tempestade', rain: 1, wind: 1 },
];
const weather = { idx: 0, rain: 0, wind: 0.15, timer: 90, dirX: 0.96, dirZ: 0.28 };
const cStorm = new THREE.Color(0x5d6670), cStormCloud = new THREE.Color(0x6a7180);
function setWeather(i, announce) {
  weather.idx = ((i % WEATHERS.length) + WEATHERS.length) % WEATHERS.length;
  weather.timer = 70 + Math.random() * 70;
  if (announce) { nameEl.textContent = WEATHERS[weather.idx].name; nameEl.style.opacity = 1; nameTimer = 2.2; }
}
function cycleWeather() { setWeather(weather.idx + 1, true); }
const RAIN_N = 900, RAIN_R = 13, RAIN_H = 12;
const rainRel = new Float32Array(RAIN_N * 3), rainPos = new Float32Array(RAIN_N * 6);
for (let i = 0; i < RAIN_N; i++) {
  rainRel[i * 3] = (Math.random() - 0.5) * 2 * RAIN_R;
  rainRel[i * 3 + 1] = Math.random() * RAIN_H - 4;
  rainRel[i * 3 + 2] = (Math.random() - 0.5) * 2 * RAIN_R;
}
const rainGeo = new THREE.BufferGeometry();
rainGeo.setAttribute('position', new THREE.BufferAttribute(rainPos, 3));
const rainMat = new THREE.LineBasicMaterial({ color: 0xc4dcf5, transparent: true, opacity: 0, depthWrite: false, fog: false });
const rainLines = new THREE.LineSegments(rainGeo, rainMat);
rainLines.frustumCulled = false; rainLines.renderOrder = 3; rainLines.visible = false; scene.add(rainLines);
const leafGeo = new THREE.BoxGeometry(0.2, 0.05, 0.2);
const leafMat = new THREE.MeshLambertMaterial({ color: new THREE.Color(tileColors[7][0] / 255, tileColors[7][1] / 255, tileColors[7][2] / 255) });
function spawnLeaf() {
  const m = new THREE.Mesh(leafGeo, leafMat);
  m.position.set(camera.position.x + (Math.random() - 0.5) * 26, camera.position.y + Math.random() * 7 - 1, camera.position.z + (Math.random() - 0.5) * 26);
  m.rotation.set(Math.random() * 3, Math.random() * 3, 0);
  scene.add(m);
  const sp = 2 + weather.wind * 5;
  particles.push({ m, vx: weather.dirX * sp + (Math.random() - 0.5), vy: Math.random() * 0.8 - 0.3, vz: weather.dirZ * sp + (Math.random() - 0.5), life: 3 + Math.random() * 2, g: 1.2 });
}
let curBio = BIO_PLAINS, bioTimer = 0, lastBio = -1;
function updateWeather(dt, now) {
  if (playing) {
    weather.timer -= dt;
    if (weather.timer <= 0) setWeather(weather.idx + 1 + Math.floor(Math.random() * (WEATHERS.length - 1)), true);
  }
  const W = WEATHERS[weather.idx], k = Math.min(1, dt * 0.35);
  weather.rain += (W.rain - weather.rain) * k;
  weather.wind += (W.wind - weather.wind) * k;
  const a = now * 0.00005 + 0.9 + Math.sin(now * 0.00013) * 0.8;   // a direcao do vento gira devagar
  weather.dirX = Math.cos(a); weather.dirZ = Math.sin(a);
  // bioma atual (atualiza duas vezes por segundo; avisa quando muda)
  bioTimer -= dt;
  if (bioTimer <= 0) {
    bioTimer = 0.5;
    if (DIM === 'earth') curBio = biomeAt(Math.floor(player.x), Math.floor(player.z));
    if (playing && lastBio >= 0 && curBio !== lastBio) { nameEl.textContent = 'Bioma: ' + BIO_NAME[curBio]; nameEl.style.opacity = 1; nameTimer = 2.2; }
    lastBio = curBio;
  }
  // chuva some debaixo d'agua, na Lua e quase some dentro de cavernas e sob copas
  let roof = false;
  const cx = Math.floor(camera.position.x), cz = Math.floor(camera.position.z), cy = Math.floor(camera.position.y);
  for (let y = cy + 2; y <= cy + 14 && !roof; y++) if (getBlock(cx, y, cz) !== AIR) roof = true;
  const showRain = playing && DIM === 'earth' && !underwater && weather.rain > 0.02;
  const goal = showRain ? (roof ? 0.12 : 0.5) * weather.rain : 0;
  rainMat.opacity += (goal - rainMat.opacity) * Math.min(1, dt * 4);
  rainLines.visible = rainMat.opacity > 0.01;
  if (rainLines.visible) {
    const ex = camera.position.x, ey = camera.position.y, ez = camera.position.z;
    const vx = weather.dirX * weather.wind * 7, vz = weather.dirZ * weather.wind * 7, vy = -18;
    for (let i = 0; i < RAIN_N; i++) {
      const r = i * 3;
      rainRel[r] += vx * dt; rainRel[r + 1] += vy * dt; rainRel[r + 2] += vz * dt;
      if (rainRel[r] > RAIN_R) rainRel[r] -= 2 * RAIN_R; else if (rainRel[r] < -RAIN_R) rainRel[r] += 2 * RAIN_R;
      if (rainRel[r + 2] > RAIN_R) rainRel[r + 2] -= 2 * RAIN_R; else if (rainRel[r + 2] < -RAIN_R) rainRel[r + 2] += 2 * RAIN_R;
      if (rainRel[r + 1] < -4) rainRel[r + 1] += RAIN_H;
      const hx = ex + rainRel[r], hy = ey + rainRel[r + 1], hz = ez + rainRel[r + 2];
      const o = i * 6;
      rainPos[o] = hx; rainPos[o + 1] = hy; rainPos[o + 2] = hz;
      rainPos[o + 3] = hx - vx * 0.05; rainPos[o + 4] = hy - vy * 0.05; rainPos[o + 5] = hz - vz * 0.05;
    }
    rainGeo.attributes.position.needsUpdate = true;
  }
  // vento forte solta folhas que voam com ele
  if (playing && DIM === 'earth' && weather.wind > 0.45 && particles.length < 380 && Math.random() < dt * (weather.wind - 0.4) * 14) spawnLeaf();
}

// ---------------------------------------------------------------- pipa no vento
// a pipa sobe e voa a favor do vento; no vento forte ela segura o jogador (cai devagar, como paraquedas)
const kite = { on: false, pos: new THREE.Vector3(), t: 0 };
const kiteGroup = new THREE.Group(); scene.add(kiteGroup); kiteGroup.visible = false;
{
  const geo = new THREE.BufferGeometry();
  const pts = { t: [0, 0.55, 0], r: [0.42, 0, 0], b: [0, -0.55, 0], l: [-0.42, 0, 0], c: [0, 0, 0] };
  const tris = [['t', 'r', 'c'], ['r', 'b', 'c'], ['b', 'l', 'c'], ['l', 't', 'c']];
  const cols = [[1.0, 0.37, 0.64], [1.0, 0.82, 0.24], [0.23, 0.65, 1.0], [0.48, 0.88, 0.48]];
  const V = [], C = [];
  tris.forEach((tr, i) => { for (const k of tr) { V.push(...pts[k]); C.push(...cols[i]); } });
  geo.setAttribute('position', new THREE.Float32BufferAttribute(V, 3));
  geo.setAttribute('color', new THREE.Float32BufferAttribute(C, 3));
  geo.computeVertexNormals();
  kiteGroup.add(new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })));
  const tailMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
  for (let i = 0; i < 4; i++) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.06, 0.06), tailMat);
    m.position.set(0, -0.7 - i * 0.22, 0); kiteGroup.add(m);
  }
}
const kiteStringGeo = new THREE.BufferGeometry();
const kiteStringPos = new Float32Array(6);
kiteStringGeo.setAttribute('position', new THREE.BufferAttribute(kiteStringPos, 3));
const kiteString = new THREE.Line(kiteStringGeo, new THREE.LineBasicMaterial({ color: 0x333333 }));
kiteString.frustumCulled = false; kiteString.visible = false; scene.add(kiteString);
function toggleKite() {
  if (!kite.on && weather.wind < 0.2) { nameEl.textContent = 'Sem vento para a pipa'; nameEl.style.opacity = 1; nameTimer = 1.8; return; }
  kite.on = !kite.on;
  if (kite.on) kite.pos.set(player.x + 2, player.y + 6, player.z);
  nameEl.textContent = kite.on ? 'Pipa no ar! No vento forte ela segura sua queda.' : 'Pipa recolhida';
  nameEl.style.opacity = 1; nameTimer = 2.2;
}
function updateKite(dt) {
  const show = kite.on && playing && DIM === 'earth';
  kiteGroup.visible = show; kiteString.visible = show;
  if (!show) return;
  const hx = player.x, hy = player.y + EYE - 0.25, hz = player.z, W = weather.wind;
  // a pipa fica a favor do vento: mais longe e mais alta quanto mais forte o vento
  const dist = 3 + 12 * W, alt = 2 + 22 * W;
  const tx = hx + weather.dirX * dist, ty = hy + alt, tz = hz + weather.dirZ * dist;
  const k = Math.min(1, dt * 2.2);
  kite.pos.x += (tx - kite.pos.x) * k; kite.pos.y += (ty - kite.pos.y) * k; kite.pos.z += (tz - kite.pos.z) * k;
  kite.t += dt;
  kiteGroup.position.copy(kite.pos);
  kiteGroup.lookAt(hx, hy, hz);
  kiteGroup.rotateZ(Math.sin(kite.t * 3) * 0.15 * (0.3 + W));
  kiteStringPos[0] = hx; kiteStringPos[1] = hy; kiteStringPos[2] = hz;
  kiteStringPos[3] = kite.pos.x; kiteStringPos[4] = kite.pos.y; kiteStringPos[5] = kite.pos.z;
  kiteStringGeo.attributes.position.needsUpdate = true;
}

// ---------------------------------------------------------------- viagem a Lua (cutscene)
const cs = { on: false, t: 0, built: false, starting: false, ending: false };
const CS_LEN = 15;
function planetTexture(kind) {
  const W = 256, H = 128, c = document.createElement('canvas'); c.width = W; c.height = H;
  const g = c.getContext('2d'), img = g.createImageData(W, H);
  const craters = [];
  if (kind === 'moon') for (let i = 0; i < 48; i++) {
    const u = Math.random() * 2 - 1, a = Math.random() * 6.283, r = Math.sqrt(1 - u * u);
    craters.push([Math.cos(a) * r, u, Math.sin(a) * r, 0.05 + Math.random() * 0.22]);
  }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const lon = (x / W) * Math.PI * 2, lat = (0.5 - y / H) * Math.PI;
    const px = Math.cos(lat) * Math.cos(lon), py = Math.sin(lat), pz = Math.cos(lat) * Math.sin(lon);
    let r, gr, b;
    if (kind === 'earth') {
      const land = n3(px * 2.6 + 10, py * 2.6, pz * 2.6) * 0.65 + n3(px * 6 + 3, py * 6, pz * 6) * 0.35;
      if (Math.abs(py) > 0.86 + (n3(px * 5, py * 5, pz * 5) - 0.5) * 0.1) { r = 236; gr = 244; b = 250; }
      else if (land > 0.52) {
        const t = Math.min(1, (land - 0.52) * 7);
        r = 72 + t * 70; gr = 152 - t * 25; b = 62 + t * 20;
      } else { const d = land / 0.52; r = 20 + d * 25; gr = 70 + d * 50; b = 170 + d * 45; }
      const cl = n3(px * 4 + 50, py * 8, pz * 4 + 50) * 0.7 + n3(px * 10, py * 10, pz * 10) * 0.3;
      if (cl > 0.6) { const k = Math.min(0.85, (cl - 0.6) * 6); r += (250 - r) * k; gr += (250 - gr) * k; b += (252 - b) * k; }
    } else {
      let v = 150 + (n3(px * 5, py * 5, pz * 5) - 0.5) * 60 + (n3(px * 14, py * 14, pz * 14) - 0.5) * 26;
      for (const cr of craters) {
        const ang = Math.acos(Math.max(-1, Math.min(1, px * cr[0] + py * cr[1] + pz * cr[2])));
        const d = ang / cr[3];
        if (d < 1) v -= 40 * (1 - d * d); else if (d < 1.12) v += 18 * (1 - (d - 1) / 0.12);
      }
      r = v; gr = v * 0.99; b = v * 1.03;
    }
    const o = (y * W + x) * 4;
    img.data[o] = r; img.data[o + 1] = gr; img.data[o + 2] = b; img.data[o + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  const t = new THREE.CanvasTexture(c);
  t.magFilter = THREE.NearestFilter; t.minFilter = THREE.NearestFilter; t.generateMipmaps = false;
  return t;
}
function buildCutscene() {
  if (cs.built) return;
  cs.built = true;
  cs.scene = new THREE.Scene();
  cs.scene.background = new THREE.Color(0x000004);
  cs.cam = new THREE.PerspectiveCamera(60, camera.aspect, 0.1, 9000);
  const sun = new THREE.DirectionalLight(0xffffff, 1.2); sun.position.set(-0.4, 0.5, 1);
  cs.scene.add(sun, new THREE.AmbientLight(0x6a7a9a, 0.9));
  const sp = new Float32Array(1600 * 3);
  for (let i = 0; i < 1600; i++) {
    const u = Math.random() * 2 - 1, a = Math.random() * 6.283, r = Math.sqrt(1 - u * u);
    sp[i * 3] = Math.cos(a) * r * 4000; sp[i * 3 + 1] = u * 4000; sp[i * 3 + 2] = Math.sin(a) * r * 4000;
  }
  const sg = new THREE.BufferGeometry(); sg.setAttribute('position', new THREE.BufferAttribute(sp, 3));
  cs.scene.add(new THREE.Points(sg, new THREE.PointsMaterial({ color: 0xffffff, size: 2.2, sizeAttenuation: false, fog: false })));
  cs.earth = new THREE.Mesh(new THREE.SphereGeometry(600, 48, 32), new THREE.MeshLambertMaterial({ map: planetTexture('earth') }));
  cs.earth.position.set(-80, -700, -100);
  const glowM = new THREE.Mesh(new THREE.SphereGeometry(640, 32, 24),
    new THREE.MeshBasicMaterial({ color: 0x4aa0ff, transparent: true, opacity: 0.2, side: THREE.BackSide, blending: THREE.AdditiveBlending, depthWrite: false }));
  glowM.position.copy(cs.earth.position);
  cs.moon = new THREE.Mesh(new THREE.SphereGeometry(260, 48, 32), new THREE.MeshLambertMaterial({ map: planetTexture('moon') }));
  cs.moon.position.set(150, 200, -2600);
  cs.scene.add(cs.earth, glowM, cs.moon);
  // astronauta de blocos (original)
  cs.astro = new THREE.Group();
  cs.body = new THREE.Group(); cs.astro.add(cs.body);
  const B = (w, h, d, col, x, y, z, basic) => mbox(cs.body, w, h, d, col, x, y, z, basic);
  B(0.8, 1.0, 0.5, 0xf2f4f8, 0, 0, 0);
  B(0.62, 0.6, 0.62, 0xf2f4f8, 0, 0.82, 0);
  B(0.5, 0.3, 0.1, 0xffc24a, 0, 0.84, 0.33, true);
  B(0.3, 0.28, 0.05, 0xe0452e, 0, 0.1, 0.27);
  B(0.62, 0.8, 0.3, 0x8a93a8, 0, 0.05, -0.4);
  B(0.25, 0.8, 0.25, 0xe6e9ef, -0.55, 0.3, 0); B(0.25, 0.8, 0.25, 0xe6e9ef, 0.55, 0.3, 0);
  B(0.3, 0.8, 0.3, 0xf2f4f8, -0.2, -0.9, 0); B(0.3, 0.8, 0.3, 0xf2f4f8, 0.2, -0.9, 0);
  B(0.32, 0.2, 0.36, 0x8a93a8, -0.2, -1.35, 0.02); B(0.32, 0.2, 0.36, 0x8a93a8, 0.2, -1.35, 0.02);
  cs.flame = new THREE.Group(); cs.flame.position.set(0, -0.2, -0.6); cs.body.add(cs.flame);
  mbox(cs.flame, 0.3, 0.3, 1, 0xff8a1f, 0, 0, -0.5, true);
  mbox(cs.flame, 0.16, 0.16, 0.7, 0xfff29a, 0, 0, -0.35, true);
  cs.body.rotation.x = Math.PI / 2;
  cs.astro.scale.setScalar(1.5);
  cs.scene.add(cs.astro);
}
const CAPTIONS = [[0, 'Subindo… o céu vai ficando escuro.'], [4.5, 'A Lua está logo ali!'], [9.5, 'Aproximando… segure firme!'], [13, 'Pouso suave.']];
const fadeEl = document.getElementById('fade'), capEl = document.getElementById('cap');
const endEl = document.getElementById('moonend'), skipEl = document.getElementById('skip');
const smooth = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const _v1 = new THREE.Vector3(), _v2 = new THREE.Vector3(), _right = new THREE.Vector3(), _up = new THREE.Vector3(), _dir = new THREE.Vector3();
const _a = new THREE.Vector3(), _c = new THREE.Vector3(), _d = new THREE.Vector3(), _ta = new THREE.Vector3();
function startMoonTrip() {
  if (cs.on || cs.starting) return;
  cs.starting = true; ascent = 0;
  try { document.exitPointerLock(); } catch (e) { /* sem trava */ }
  fadeEl.style.transition = 'opacity .8s'; fadeEl.style.opacity = 1;
  setTimeout(() => {
    buildCutscene();
    cs.on = true; cs.t = 0; cs.ending = false; cs.starting = false;
    document.body.classList.add('cs'); document.body.classList.remove('csend');
    for (const k in keys) keys[k] = false;
    fadeEl.style.transition = 'opacity 1.2s'; fadeEl.style.opacity = 0;
  }, 900);
}
function skipCutscene() { if (cs.on && cs.t < CS_LEN) cs.t = CS_LEN; }
function endMoonTrip() {
  endEl.style.display = 'none';
  fadeEl.style.transition = 'opacity .6s'; fadeEl.style.opacity = 1;
  startPlay();
  setTimeout(() => {
    cs.on = false; cs.ending = false; ascent = 0;
    document.body.classList.remove('cs', 'csend');
    switchDim('moon');
    nameEl.textContent = 'Bem-vindo à Lua!'; nameEl.style.opacity = 1; nameTimer = 3;
    fadeEl.style.transition = 'opacity 1s'; fadeEl.style.opacity = 0;
  }, 700);
}
function switchDim(to) {
  if (to === DIM) return;
  dimPos[DIM] = { x: player.x, y: player.y, z: player.z, yaw: player.yaw, pitch: player.pitch };
  DIM = to;
  edits = dimEdits[to];
  for (const ch of Array.from(chunks.values())) disposeChunk(ch);
  clearMobs();
  lastPcx = 1e9;
  player.vx = player.vy = player.vz = 0; player.fly = false;
  const p = to === 'moon' ? dimPos.moon : null;
  if (p) { player.x = p.x; player.y = p.y; player.z = p.z; player.yaw = p.yaw; player.pitch = p.pitch; }
  else if (to === 'moon') { player.x = 8.5; player.z = 8.5; player.y = moonH(8, 8) + 3; player.yaw = 0; player.pitch = -0.2; }
  else respawn();
  applyDimUI();
  preload(2);
  saveDirty = true; saveNow();
}
function applyDimUI() {
  if (cloudMesh) cloudMesh.visible = DIM === 'earth';
  updateMenu();
}
document.getElementById('back').addEventListener('click', endMoonTrip);
skipEl.addEventListener('click', skipCutscene);
function updateCutscene(dt) {
  cs.t += dt;
  const t = cs.t, u = Math.min(1, t / CS_LEN);
  cs.cam.aspect = camera.aspect;
  // trajeto: do ponto de partida ate perto da superficie da Lua (devagar, acelera, freia)
  _dir.copy(cs.moon.position).normalize();
  const L = cs.moon.position.length() - 260 - 7;
  const e = u * u * (3 - 2 * u), speed = 6 * u * (1 - u);
  cs.astro.position.copy(_dir).multiplyScalar(L * e);
  cs.astro.lookAt(cs.moon.position);
  cs.body.rotation.z = Math.sin(t * 2) * 0.08;
  cs.flame.scale.set(1, 1, (0.3 + 0.9 * speed) * (0.85 + Math.random() * 0.3));
  cs.earth.rotation.y += dt * 0.02; cs.moon.rotation.y += dt * 0.03;
  // camera: orbita -> persegue -> plano lateral no pouso
  _right.crossVectors(_dir, _v1.set(0, 1, 0)).normalize();
  _up.crossVectors(_right, _dir).normalize();
  const ang = 0.5 + t * 0.35, A = cs.astro.position;
  _a.copy(A).addScaledVector(_right, Math.cos(ang) * 7).addScaledVector(_up, 2).addScaledVector(_dir, -Math.sin(ang) * 7);
  _c.copy(A).addScaledVector(_dir, -9).addScaledVector(_up, 2.8);
  _d.copy(A).addScaledVector(_right, 11).addScaledVector(_up, 3).addScaledVector(_dir, -2);
  const w1 = smooth(0.28, 0.45, u), w2 = smooth(0.8, 0.92, u);
  cs.cam.position.copy(_a).lerp(_c, w1).lerp(_d, w2);
  _ta.copy(A).addScaledVector(_dir, 6 * w1 * (1 - w2));
  cs.cam.lookAt(_ta);
  cs.cam.fov = 60 + 12 * speed; cs.cam.updateProjectionMatrix();
  let cap = '';
  for (const [ts, txt] of CAPTIONS) if (t >= ts) cap = txt;
  if (capEl.textContent !== cap) capEl.textContent = cap;
  if (t >= CS_LEN && !cs.ending) {
    cs.ending = true;
    fadeEl.style.transition = 'opacity .9s'; fadeEl.style.opacity = 1;
    setTimeout(() => {
      document.body.classList.add('csend');
      capEl.textContent = '';
      endEl.style.display = 'flex';
      fadeEl.style.transition = 'opacity 1.2s'; fadeEl.style.opacity = 0;
    }, 1000);
  }
}

// ---------------------------------------------------------------- loop
const coordsEl = document.getElementById('coords'), fpsEl = document.getElementById('fps'), modeEl = document.getElementById('mode');
const waterEl = document.getElementById('water');
let last = performance.now(), fpsAcc = 0, fpsN = 0, hintStage = 0;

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
  if (!cs.on && !cs.starting && DIM === 'earth') {
    if (active() && player.fly && player.vy > 2 && player.y > 60) ascent += dt;
    else if (ascent > 0) ascent = Math.max(0, ascent - dt * 0.35);
    if (ascent > 15 && hintStage < 1) { hintStage = 1; nameEl.textContent = 'Tem algo brilhando lá em cima… continue subindo!'; nameEl.style.opacity = 1; nameTimer = 3.5; }
    if (ascent > 40 && hintStage < 2) { hintStage = 2; nameEl.textContent = 'A Lua está ficando enorme!'; nameEl.style.opacity = 1; nameTimer = 3.5; }
    if (ascent < 5) hintStage = 0;
    if (ascent >= ASCENT_NEEDED) startMoonTrip();
  }
  updateChunks(2, 2);
  updateParticles(dt);
  updateRings(dt);
  if (playing) waterFX(dt);
  updateMobs(playing ? dt : 0);
  updateFireflies(now / 1000);
  updateClouds(playing ? dt : dt * 0.3);
  updateWeather(playing ? dt : dt * 0.3, now);
  updateKite(dt);

  camera.position.set(player.x, player.y + EYE, player.z);
  if (shake > 0) { camera.position.x += (Math.random() - 0.5) * shake; camera.position.y += (Math.random() - 0.5) * shake; shake = Math.max(0, shake - dt * 1.6); }
  camera.rotation.set(player.pitch, player.yaw, 0);
  camera.updateMatrixWorld();

  const uw = getBlock(Math.floor(camera.position.x), Math.floor(camera.position.y), Math.floor(camera.position.z)) === WATER;
  if (uw !== underwater) { underwater = uw; waterEl.style.display = uw ? 'block' : 'none'; setFog(); }
  // debaixo d'agua nao se ve o ceu, o sol, a lua nem as nuvens (elas ignoram a nevoa e apareciam flutuando)
  sky.visible = !underwater;
  if (cloudMesh) cloudMesh.visible = !underwater && DIM === 'earth';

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
  const bioTxt = DIM === 'moon' ? 'Lua' : WEATHERS[weather.idx].name + ' · ' + BIO_NAME[curBio];
  modeEl.textContent = bioTxt + (player.fly ? ' · Voando' : (player.inWater ? ' · Nadando' : '')) + (kite.on ? ' · Pipa' : '');
  waterU.uTime.value = now / 1000;
  if (cs.on) { updateCutscene(dt); renderer.render(cs.scene, cs.cam); }
  else renderer.render(scene, camera);
}

// ---------------------------------------------------------------- inicio
function preload(r) {
  const pcx = Math.floor(player.x) >> 4, pcz = Math.floor(player.z) >> 4;
  for (let dz = -r - 1; dz <= r + 1; dz++) for (let dx = -r - 1; dx <= r + 1; dx++) if (!chunks.has(key(pcx + dx, pcz + dz))) genChunk(pcx + dx, pcz + dz);
  for (let dz = -r; dz <= r; dz++) for (let dx = -r; dx <= r; dx++) { const c = chunks.get(key(pcx + dx, pcz + dz)); if (c && !c.meshed) remesh(c); }
}
function init() {
  applySettings(false);
  // na Terra o jogador sempre nasce no litoral (findSpawn); a posicao salva so vale para a Lua
  const sp = DIM === 'earth' ? null : (dimPos[DIM] || null);
  if (sp) {
    Object.assign(player, sp);
    player.y += 0.05;
  } else if (DIM === 'moon') {
    player.x = 8.5; player.z = 8.5; player.y = moonH(8, 8) + 3; player.yaw = 0; player.pitch = -0.2;
  } else {
    const s = findSpawn();
    player.x = s[0] + 0.5; player.z = s[2] + 0.5; player.y = s[1] + 2;
    player.yaw = s[3] || 0; player.pitch = -0.12;
  }
  applyDimUI();
  setFog();
  preload(2);
  last = performance.now();
  requestAnimationFrame(frame);
  loadingEl.style.display = 'none';
}
// permite que testes automatizados abram o jogo sem clique
window.__blocoverso = { cs, startMoonTrip, setAscent: v => { ascent = v; }, player, startPlay, getBlock, setBlock, chunks, mobs, addMob, setTime: t => { timeOfDay = t; }, switchDim, favelaZone, riverBridge, riverX, moonH, findSpawn, heightAt, coastDist, getDim: () => DIM, rings, particles, splash, weather, inv, getHot: () => HOTBAR, biomeAt, oreAt, setWeather, openInv, closeInv, addItem, takeItem, invCount, getTarget: () => target, doBreak, doPlace, BIO_NAME, WEATHERS, TREE_CHANCE, genChunk, kite, toggleKite };
setTimeout(init, 30);
})();
