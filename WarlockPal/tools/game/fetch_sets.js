// Run in a browser with a wago.tools page open (javascript tool, top-level await).
// Returns sets.tsv: WoW Forever's own item sets (pieces), their bonus spells per piece count with the
// game's description, and each bonus spell's effects (aura + base points) for the sets SetData.lua lists.
// Then: python3 -I sync_sets.py sets.tsv ../../SetData.lua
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
	const [IS, ISS, SP, SE] = await Promise.all(['ItemSet', 'ItemSetSpell', 'Spell', 'SpellEffect'].map(get));
	// the sets SetData.lua lists (add an id here to bring a new set in)
	const ids = [1954, 1953, 529, 499, 481, 500, 536, 421, 520, 518, 1681, 183, 122, 81, 2100, 1972, 2134, 2133, 2139, 391, 1734, 345, 1760, 541, 1633, 485];
	const desc = Object.fromEntries(SP.map(r => [r.ID, r.Description_lang]));
	const bonus = {}; for (const r of ISS) (bonus[r.ItemSetID] = bonus[r.ItemSetID] || []).push(r);
	const by = {}; for (const e of SE) if (e.DifficultyID == '0') (by[e.SpellID] = by[e.SpellID] || []).push(e);
	const out = ['# build ' + B + ': ItemSet + ItemSetSpell + Spell (bonus descriptions, $-tokens unresolved)', '# set\tid\tname\tpieces', '# bonus\tset id\tthreshold\tspell id\tdescription'];
	const spells = new Set();
	for (const id of ids) { const s = IS.find(r => r.ID == String(id)); if (!s) continue;
		const g = []; for (let i = 0; i < 17; i++) { const v = s['ItemID_' + i]; if (v && v != '0') g.push(v) }
		out.push(['set', id, s.Name_lang, g.join(',')].join('\t'));
		for (const b of (bonus[id] || []).sort((a, b) => a.Threshold - b.Threshold || a.SpellID - b.SpellID)) {
			spells.add(b.SpellID); out.push(['bonus', id, b.Threshold, b.SpellID, (desc[b.SpellID] || '').replace(/[\t\r\n]+/g, ' ')].join('\t')) } }
	out.push('# effect\tspell id\teffects (e<effect>a<aura>m<misc>=<base points>)');
	for (const id of spells) out.push('effect\t' + id + '\t' + (by[id] || []).sort((a, b) => a.EffectIndex - b.EffectIndex)
		.map(e => `e${e.Effect}a${e.EffectAura}m${e.EffectMiscValue_0}=${e.EffectBasePointsF}`).join(' '));
	return out.join('\n');
})()
