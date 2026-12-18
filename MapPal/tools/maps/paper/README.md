Paper view (game parchment maps), MapPal 1.30/1.31.
- Placement: uimap_assign.json = retail UiMapAssignment (wago.tools, build 12.x) first row per uiMap. wowf/classic tables on wago lack dungeon rows.
- Art: art.json/ids.json = tile FDIDs from retail UiMapArtTile + community listfile (curl github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv). Scholomance: classic "scholomance" folder (s306-309), not "scholomanceold".
- Stitch on device: _retired/mapwork/paper/all.py style (casc read_fdid, 4x3 tiles, crop 1002x668) -> ui<uimap>.jpg.
- masks2.py: drawn-area mask = |sheet - median of all sheets| (80x54 cells). skulls.json = art boss skulls (template match, opencv).
- gen_paper.py -> Lua paper blocks (sheets with RLE mask; place[x,y] = sheet list for multi-sheet maps). Strat Malor/Skul/Hearthsinger hand-set to sheet 1.
- Skipped (stacked floors, marks can't be sorted yet): BRS 229, Scholomance 289, SFK 33, BWL 469. BRD 230 uses room names (brd_boxes.py).
