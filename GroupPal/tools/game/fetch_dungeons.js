// Run in a browser on https://wago.tools (a page of that site must be open).
// Reads WoW Forever's own game tables (product "wowf") for the newest build and returns
// dungeons.tsv: one line per LFG dungeon with the level the game tunes it for, then the
// game's dungeon and raid maps (the names GetInstanceInfo() gives). Save the result as dungeons.tsv.
(async () => {
	const builds = await fetch('/api/builds').then(r => r.json());
	const B = builds.wowf[0].version;
	function parse(t) { const rows = []; let row = [], f = '', q = false;
		for (let i = 0; i < t.length; i++) { const c = t[i];
			if (q) { if (c == '"') { if (t[i + 1] == '"') { f += '"'; i++ } else q = false } else f += c }
			else if (c == '"') q = true; else if (c == ',') { row.push(f); f = '' }
			else if (c == '\n') { row.push(f); rows.push(row); row = []; f = '' } else if (c != '\r') f += c }
		if (f || row.length) { row.push(f); rows.push(row) }
		const h = rows.shift(); return rows.filter(r => r.length > 1).map(r => Object.fromEntries(h.map((k, i) => [k, r[i]]))) }
	const get = n => fetch(`/db2/${n}/csv?build=${B}`).then(r => r.text()).then(parse);
	const [L, CT, M] = await Promise.all([get('LFGDungeons'), get('ContentTuning'), get('Map')]);
	const ct = Object.fromEntries(CT.map(r => [r.ID, r]));
	const out = ['# build ' + B, '# lfg<TAB>id<TAB>name<TAB>faction(-1 both,0 horde,1 alliance)<TAB>level'];
	for (const r of L) if (r.TypeID == '0') out.push(['lfg', r.ID, r.Name_lang, r.Faction, (ct[r.ContentTuningID] || {}).MinLevelSquish || 0].join('\t'));
	out.push('# map<TAB>id<TAB>name<TAB>instanceType(1 dungeon,2 raid)<TAB>maxPlayers');
	for (const r of M) if (r.InstanceType == '1' || r.InstanceType == '2') out.push(['map', r.ID, r.MapName_lang, r.InstanceType, r.MaxPlayers].join('\t'));
	return out.join('\n');
})()
