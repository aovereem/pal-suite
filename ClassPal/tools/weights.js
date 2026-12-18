// ClassPal stat weights: value of ONE point of each stat (ratings per rating point), per class and spec.
// GUESSES from classic theorycraft, tuned so the main stat is about 1. Shared by the browser picker
// (select.js) and turned into ClassPal/Weights.lua by gen.js. Rating rates at 60 on Forever:
// 14 crit rating, 10 hit, 10 haste per 1% (WarlockPal's numbers).
const caster = (school, o = {}) => Object.assign({ sp: 1, spd: 1, [school]: 1, crit: 0.75, hit: 1.2, haste: 0.8, int: 0.4,
  spi: 0.15, mp5: 0.7, sta: 0.1, pen: 0.3, wand: 0.3 }, o);
const healer = (o = {}) => Object.assign({ heal: 1, sp: 1, int: 0.8, spi: 0.4, mp5: 2, crit: 0.7, haste: 0.6, sta: 0.15 }, o);
const melee = (o = {}) => Object.assign({ ap: 1, str: 2, agi: 1.1, crit: 1.5, hit: 2, haste: 1.3, exp: 1.6, dps: 12, sta: 0.2 }, o);
const tank = (o = {}) => Object.assign({ sta: 1.2, armor: 0.12, def: 1.5, dodge: 1.4, parry: 1.1, block: 0.7, blockv: 0.5,
  agi: 0.9, str: 0.6, hit: 0.8, exp: 0.8, ap: 0.15, dps: 3, hp5: 0.5 }, o);
const W = {
  WARRIOR: { role: 'melee', specs: [
    ['arms', 'Arms', melee({ dps: 14 })], ['fury', 'Fury', melee()], ['prot', 'Protection', tank()] ] },
  PALADIN: { role: 'hybrid', specs: [
    ['holy', 'Holy', healer()], ['prot', 'Protection', tank({ sp: 0.4, spd: 0.4, holy: 0.4, int: 0.3, mp5: 0.5 })],
    ['ret', 'Retribution', melee({ dps: 14, sp: 0.3, spd: 0.3, holy: 0.3, int: 0.25, mp5: 0.4 })] ] },
  HUNTER: { role: 'ranged', specs: [
    ['bm', 'Beast Mastery', { rap: 1, ap: 1, agi: 2, crit: 1.4, hit: 2, haste: 1.2, rdps: 14, int: 0.35, mp5: 0.7, sta: 0.2, spi: 0.05, dps: 1 }],
    ['mm', 'Marksmanship', { rap: 1, ap: 1, agi: 2, crit: 1.5, hit: 2, haste: 1.2, rdps: 16, int: 0.3, mp5: 0.6, sta: 0.2, dps: 1 }],
    ['sv', 'Survival', { rap: 1, ap: 1, agi: 2.3, crit: 1.4, hit: 2, haste: 1.1, rdps: 13, int: 0.3, mp5: 0.6, sta: 0.2, dps: 2 }] ] },
  ROGUE: { role: 'melee', specs: [
    ['assassination', 'Assassination', melee({ str: 1, agi: 1.9, crit: 1.6, dps: 11 })],
    ['combat', 'Combat', melee({ str: 1, agi: 1.8, dps: 13 })],
    ['subtlety', 'Subtlety', melee({ str: 1, agi: 1.9, dps: 11 })] ] },
  PRIEST: { role: 'caster', specs: [
    ['disc', 'Discipline', healer({ spi: 0.5 })], ['holy', 'Holy', healer({ spi: 0.6 })],
    ['shadow', 'Shadow', caster('shadow', { spi: 0.3, hit: 1.3 })] ] },
  SHAMAN: { role: 'hybrid', specs: [
    ['elemental', 'Elemental', caster('nature', { fire: 0.3, frost: 0.2 })],
    ['enhancement', 'Enhancement', melee({ dps: 14, int: 0.15, sp: 0.15, spd: 0.15, mp5: 0.3 })],
    ['resto', 'Restoration', healer({ mp5: 2.2, spi: 0.2 })] ] },
  MAGE: { role: 'caster', specs: [
    ['arcane', 'Arcane', caster('arcane', { spi: 0.3, int: 0.5 })], ['fire', 'Fire', caster('fire', { crit: 0.85 })],
    ['frost', 'Frost', caster('frost')] ] },
  WARLOCK: { role: 'caster', specs: [ // WarlockPal's own profiles, per rating point
    ['affliction', 'Affliction', { sp: 1, spd: 1, shadow: 1, fire: 0.05, crit: 10/14, hit: 1.2, haste: 0.6, int: 0.35, sta: 0.1, spi: 0.2, mp5: 0.6, pen: 0.3, wand: 0.3 }],
    ['demonology', 'Demonology', { sp: 1, spd: 1, shadow: 0.85, fire: 0.5, crit: 8/14, hit: 1.3, haste: 0.8, int: 0.35, sta: 0.3, spi: 0.2, mp5: 0.6, pen: 0.3, wand: 0.3 }],
    ['destruction', 'Destruction', { sp: 1, spd: 1, shadow: 0.15, fire: 1, crit: 11/14, hit: 1.2, haste: 0.9, int: 0.4, sta: 0.1, spi: 0.15, mp5: 0.6, pen: 0.3, wand: 0.3 }] ] },
  DRUID: { role: 'hybrid', specs: [
    ['balance', 'Balance', caster('arcane', { nature: 1, spi: 0.25 })],
    ['feral', 'Feral (cat)', { agi: 2.2, str: 2, ap: 1, fap: 1, crit: 1.5, hit: 2, haste: 1, exp: 1.6, sta: 0.2 }],
    ['bear', 'Feral (bear)', tank({ armor: 0.2, agi: 1.2, fap: 0.3, parry: 0, block: 0, blockv: 0, dps: 0 })],
    ['resto', 'Restoration', healer({ spi: 0.7 })] ] },
};
// Below max level (unless you set the weights yourself): mobs are your level, you fight alone more.
const LEVELING = { caster: { sta: 0.5, spi: 0.5, mp5: 0.8, hitMul: 0.5, wand: 1.2 }, melee: { sta: 0.4, hp5: 0.3, hitMul: 0.6 },
  ranged: { sta: 0.4, hitMul: 0.6 }, hybrid: { sta: 0.45, spi: 0.3, hitMul: 0.6 } };
if (typeof module != 'undefined') module.exports = { W, LEVELING };
if (typeof window != 'undefined') { window._W = W; window._LEV = LEVELING; }
