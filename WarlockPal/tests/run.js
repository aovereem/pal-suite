// Runs mock.lua, then the addon files (TOC order), then test.lua in fengari.
const fs = require('fs');
const path = require('path');
const { lua, lauxlib, lualib, to_luastring } = require('fengari');

const addonDir = process.argv[2] || path.join(__dirname, '..');
const toc = fs.readFileSync(path.join(addonDir, 'WarlockPal.toc'), 'utf8');
const files = toc.split(/\r?\n/).filter(l => l.trim() && !l.startsWith('#'));

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

// ADDON_FILES = { {name=..., src=...}, ... }
lua.lua_createtable(L, files.length, 0);
files.forEach((f, i) => {
  lua.lua_createtable(L, 0, 2);
  lua.lua_pushstring(L, to_luastring(f));
  lua.lua_setfield(L, -2, to_luastring('name'));
  lua.lua_pushstring(L, to_luastring(fs.readFileSync(path.join(addonDir, f), 'utf8')));
  lua.lua_setfield(L, -2, to_luastring('src'));
  lua.lua_rawseti(L, -2, i + 1);
});
lua.lua_setglobal(L, to_luastring('ADDON_FILES'));

function run(file) {
  const src = fs.readFileSync(path.join(__dirname, file));
  if (lauxlib.luaL_loadbuffer(L, src, null, to_luastring('@' + file)) !== lua.LUA_OK ||
      lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    console.error('Lua error:', lua.lua_tojsstring(L, -1));
    process.exit(1);
  }
}

run('mock.lua');
// the mock captures print() into the chat log; give the test a real printer
lua.lua_pushjsfunction(L, (L2) => {
  const n = lua.lua_gettop(L2);
  const parts = [];
  for (let i = 1; i <= n; i++) parts.push(lauxlib.luaL_tolstring(L2, i) && lua.lua_tojsstring(L2, -1));
  console.log(parts.join(' '));
  return 0;
});
lua.lua_setglobal(L, to_luastring('out'));
run(process.argv[3] || 'test.lua');
