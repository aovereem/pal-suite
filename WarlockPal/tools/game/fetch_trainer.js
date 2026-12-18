// Run in a browser with a wago.tools page open (javascript tool, top-level await).
// Reads WoW Forever's own game tables (product "wowf", newest build) and returns trainer.tsv:
// every warlock spell rank on the three warlock skill lines with the level the game gives it,
// the talent it needs (later ranks of talent spells) and the items that teach it.
// Then: python3 -I build_leveling.py trainer.tsv <QuestieDB>/data/Forever/foreverItemDB.lua ../../LevelingData.lua <date>
await (async () => {
	const B = (await fetch('/api/builds').then(r => r.json())).wowf[0].version;
	function parse(t) { const rows = []; let row = [], f = '', q = false;
		for (let i = 0; i < t.length; i++) { const c = t[i];
			if (q) { if (c == '"') { if (t[i + 1] == '"') { f += '"'; i++ } else q = false } else f += c }
			else if (c == '"') q = true; else if (c == ',') { row.push(f); f = '' }
			else if (c == '\n') { row.push(f); rows.push(row); row = []; f = '' } else if (c != '\r') f += c }
		if (f || row.length) { row.push(f); rows.push(row) }
		const h = rows.shift(); return rows.filter(r => r.length > 1).map(r => Object.fromEntries(h.map((k, i) => [k, r[i]]))) }
	const get = n => fetch(`/db2/${n}/csv?build=${B}`).then(r => r.text()).then(parse);
	const [SLA, SL, SN, SP, T, IE, X] = await Promise.all(['SkillLineAbility', 'SpellLevels', 'SpellName', 'Spell',
		'Talent', 'ItemEffect', 'ItemXItemEffect'].map(get));
	const lines = new Set(['354', '355', '593']);   // Demonology, Affliction, Destruction
	const nm = Object.fromEntries(SN.map(r => [r.ID, r.Name_lang]));
	const sub = Object.fromEntries(SP.map(r => [r.ID, r.NameSubtext_lang]));
	const lv = Object.fromEntries(SL.filter(r => r.DifficultyID == '0').map(r => [r.SpellID, r]));
	const talentIds = new Set(), talentNames = {};
	for (const t of T) for (let i = 0; i < 9; i++) { const s = t['SpellRank_' + i];
		if (s && s != '0') { talentIds.add(s); if (nm[s]) talentNames[nm[s]] = talentNames[nm[s]] || s } }
	const eff = {}; for (const r of IE) if (r.TriggerType == '6') eff[r.ID] = r.SpellID;   // 6 = "use: learn"
	const items = {}; for (const r of X) if (eff[r.ItemEffectID]) (items[eff[r.ItemEffectID]] = items[eff[r.ItemEffectID]] || []).push(r.ItemID);
	const seen = new Set(), rows = [];
	for (const r of SLA) {
		if (!lines.has(r.SkillLine) || seen.has(r.Spell) || r.AcquireMethod != '0') continue;   // runes, auto-learned
		seen.add(r.Spell);
		const level = lv[r.Spell] ? +lv[r.Spell].SpellLevel : 0, n = nm[r.Spell] || '', s = sub[r.Spell] || '';
		if (level < 2 || !n || / Effect$/.test(n) || s == 'Summon' || talentIds.has(r.Spell)) continue;
		rows.push([level, r.Spell, n, s, talentNames[n] || 0, (items[r.Spell] || []).join(',') || '-']);
	}
	rows.sort((a, b) => a[0] - b[0] || a[2].localeCompare(b[2]) || a[1] - b[1]);
	return ['# build ' + B + ': SkillLineAbility (warlock lines 354/355/593, AcquireMethod 0) + SpellLevels + SpellName + Spell + Talent + ItemEffect/ItemXItemEffect',
		'# level\tspell id\tname\trank\ttalent spell it needs (0 none)\titems that teach it (- none)'].concat(rows.map(r => r.join('\t'))).join('\n');
})()
