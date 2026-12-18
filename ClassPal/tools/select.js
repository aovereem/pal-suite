// Run in the desktop browser pane on a wowhead.com/forever page after fetch_items.js filled window._wh.
// Picks every item that is ever in the top N for its slot at some level 1-60, for some class profile
// and filter (dungeon only / +PvP / +raid / all), then prints one compact line per item.
(() => {
const WEIGHTS = window._W; // set by weights.js
const RPP = { crit: 14, hit: 10, haste: 10 };
const STAT = { str:'str', agi:'agi', sta:'sta', int:'int', spi:'spi', atkpwr:'ap', rgdatkpwr:'rap', feratkpwr:'fap',
  splpwr:'sp', splheal:'heal', spldmg:'spd', firsplpwr:'fire', frosplpwr:'frost', shasplpwr:'shadow', arcsplpwr:'arcane',
  natsplpwr:'nature', holsplpwr:'holy', critstrkrtng:'crit', hitrtng:'hit', hastertng:'haste', exprtng:'exp', manargn:'mp5',
  healthrgn:'hp5', defrtng:'def', dodgertng:'dodge', parryrtng:'parry', blockrtng:'block', blockamount:'blockv', splpen:'pen' };
const all = {};
for (const p of Object.values(_wh.pages)) {
  for (const it of p.items) { if (!all[it.id]) all[it.id] = { it, eq: null }; }
  for (const [id, e] of Object.entries(p.eq)) { let j = e.jsonequip; if (typeof j == 'string') try { j = JSON.parse(j) } catch (x) {} ; if (all[id]) all[id].eq = j || {}; }
}
// slot code from inventory type
const SLOT = {1:'head',2:'neck',3:'shoulder',5:'chest',20:'chest',6:'waist',7:'legs',8:'feet',9:'wrist',10:'hands',11:'finger',12:'trinket',16:'back',
  13:'1h',21:'mh',22:'oh',14:'shield',23:'held',17:'2h',15:'ranged',26:'ranged',25:'ranged',28:'relic'};
const items = [];
for (const { it, eq } of Object.values(all)) {
  const slot = SLOT[it.slotbak || it.slot]; if (!slot || !eq) continue;
  if (it.quality < 2 && !(it.quality == 1 && (it.reqlevel || 0) <= 15)) continue;
  let req = it.reqlevel || eq.reqlevel || 0; const ilvl = it.level || 0;
  const src = (it.source || [])[0], sm = (it.sourcemore || [])[0] || {};
  if (req < ilvl - 12) { if (!src) continue; req = Math.min(60, Math.max(1, ilvl - 5)); }
  if (req > 60) continue;
  const s = {};
  for (const [k, v] of Object.entries(eq)) if (STAT[k] && typeof v == 'number' && v) s[STAT[k]] = v;
  if (eq.mlehitpct) s.hit = (s.hit || 0) + eq.mlehitpct * 10;
  if (eq.armor) s.armor = eq.armor; 
  if (eq.dps) s.dps = Math.round(eq.dps * 10) / 10;
  if (eq.speed) s.spd2 = eq.speed;
  const type = it.classs == 4 ? 'a' + it.subclass : it.classs == 2 ? 'w' + it.subclass : '?';
  items.push({ id: it.id, slot, type, req, q: it.quality, cls: eq.classes || it.reqclass || 0, side: it.side || 0, s, src, sm, ilvl, set: eq.itemset || 0 });
}
window._items = items;
return items.length;
})()

// ---- part 2: tags, usability, picks (run after part 1) ----
(() => {
const W = window._W, LEV = window._LEV;
const RAIDZ = new Set([3456, 3428, 3429, 2717, 2677, 1977, 2159, 16597, 16871]);
const PVPF = new Set([509, 510, 729, 730, 889, 890]);
const PVPN = /^(Blood Guard's|Legionnaire's|Champion's|Lieutenant Commander's|Knight-Lieutenant's|Knight-Captain's|Warlord's|Field Marshal's|General's|Marshal's|Grand Marshal's|High Warlord's|Stone Guard's|Sergeant's|Master Sergeant's|Defiler's|Highlander's|Sentinel's|Outrider's|Arathor|Frostwolf|Stormpike|Warsong|Silverwing|Lieutenant General's|Commander's|Captain's)/;
const names = {}; for (const p of Object.values(_wh.pages)) for (const it of p.items) names[it.id] = it.name;
for (const it of _items) {
  const z = it.sm.z, t = it.src;
  if (t == 3 || PVPN.test(names[it.id] || '') ) it.tag = 'P';
  else if (t == 2 && (RAIDZ.has(z) || (!z && it.ilvl >= 70))) it.tag = 'R';
  else if (t == 4 && it.ilvl >= 72) it.tag = 'R';
  else if (t == 5 && it.ilvl >= 90) it.tag = 'E';
  else it.tag = 'D';
}
const C = { WARRIOR: 1, PALADIN: 2, HUNTER: 4, ROGUE: 8, PRIEST: 16, SHAMAN: 64, MAGE: 128, WARLOCK: 256, DRUID: 1024 };
const WPN = { 0: 'WPHS', 1: 'WPHS', 2: 'WHR', 3: 'WHR', 4: 'WPRSDQ', 5: 'WPSD', 6: 'WPH', 7: 'WPHRML', 8: 'WPH', 10: 'WHSMLQD', 13: 'WHRSD', 15: 'WHRSMLQD', 16: 'WHR', 18: 'WHR', 19: 'MLQ' };
const LET = { WARRIOR: 'W', PALADIN: 'P', HUNTER: 'H', ROGUE: 'R', PRIEST: 'Q', SHAMAN: 'S', MAGE: 'M', WARLOCK: 'L', DRUID: 'D' };
function usable(cls, it, L) {
  if (it.cls && !(it.cls & C[cls])) return false;
  const l = LET[cls], t = it.type;
  if (t[0] == 'a') { const s = +t.slice(1);
    if (s == 0 || s == 1) return true;
    if (s == 2) return 'WPHRSD'.includes(l);
    if (s == 3) return 'WP'.includes(l) || ('HS'.includes(l) && L >= 40);
    if (s == 4) return 'WP'.includes(l) && L >= 40;
    if (s == 6) return 'WPS'.includes(l);
    if (s == 7) return l == 'P'; if (s == 8) return l == 'D'; if (s == 9) return l == 'S';
    return false; }
  if (t[0] == 'w') return (WPN[+t.slice(1)] || '').includes(l);
  return false;
}
const DW = { WARRIOR: 20, ROGUE: 10, HUNTER: 20 };
function groups(cls, it, L) { // which pick lists an item can go into
  const s = it.slot;
  if (s == '1h') return DW[cls] && L >= DW[cls] ? ['mh', 'oh'] : ['mh'];
  if (s == 'mh') return ['mh']; if (s == '2h') return ['2h'];
  if (s == 'oh') return DW[cls] && L >= DW[cls] ? ['oh'] : [];
  if (s == 'shield' || s == 'held') return ['oh'];
  return [s];
}
function weights(cls, spec, L) {
  const w = Object.assign({}, spec[2]); const role = W[cls].role;
  if (L < 60) { const a = LEV[role] || {}; for (const [k, v] of Object.entries(a)) { if (k == 'hitMul') w.hit = (w.hit || 0) * v; else w[k] = Math.max(w[k] || 0, v); } }
  return w;
}
function score(it, w, cls) {
  let t = 0;
  for (const [k, v] of Object.entries(it.s)) {
    if (k == 'dps') { const r = it.slot == 'ranged'; t += v * (r ? (it.type == 'w19' ? (w.wand || 0) : (w.rdps || 0)) : (w.dps || 0)); }
    else if (k != 'spd2') t += v * (w[k] || 0);
  }
  if (it.q >= 2) t += 0.01 * it.ilvl; // tie break
  return t;
}
const KEEP = { finger: 4, trinket: 4 };
const FILTERS = [t => t == 'D', t => t == 'D' || t == 'P', t => t != 'P', () => true];
const picked = {};
for (const cls of Object.keys(W)) for (const spec of W[cls].specs) for (let L = 1; L <= 60; L++) {
  const w = weights(cls, spec, L);
  const pool = _items.filter(it => it.req <= L && usable(cls, it, L));
  const sc = pool.map(it => [it, score(it, w, cls)]);
  for (const f of FILTERS) {
    const by = {};
    for (const [it, s] of sc) { if (!f(it.tag) || s <= 0.02 * it.ilvl) continue; for (const g of groups(cls, it, L)) (by[g] = by[g] || []).push([it, s]); }
    for (const [g, list] of Object.entries(by)) { list.sort((a, b) => b[1] - a[1]); for (const [it] of list.slice(0, KEEP[g] || 3)) { (picked[it.id] = picked[it.id] || new Set()).add(LET[cls]); } }
  }
}
window._picked = picked;
return Object.keys(picked).length;
})()
