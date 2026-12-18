const fs=require('fs'), path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const dir=process.argv[2], test=process.argv[3];
const toc=fs.readFileSync(path.join(dir,'WarlockPal.toc'),'utf8').split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
const L=lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
lua.lua_pushjsfunction(L, function(L){ const n=lua.lua_gettop(L); const a=[]; for(let i=1;i<=n;i++) a.push(lauxlib.luaL_tolstring(L,i) && lua.lua_tojsstring(L,-1)); console.log(a.join(' ')); return 0;}); lua.lua_setglobal(L,to_luastring('out'));
lua.lua_newtable(L);
toc.forEach((f,i)=>{ lua.lua_newtable(L); lua.lua_pushstring(L,to_luastring(f)); lua.lua_setfield(L,-2,to_luastring('name')); lua.lua_pushstring(L,to_luastring(fs.readFileSync(path.join(dir,f.trim()),'latin1'))); lua.lua_setfield(L,-2,to_luastring('src')); lua.lua_rawseti(L,-2,i+1); });
lua.lua_setglobal(L,to_luastring('ADDON_FILES'));
for (const f of [path.join(dir,'tests/mock.lua'), test]) { if(lauxlib.luaL_dostring(L,to_luastring(fs.readFileSync(f,'latin1')))!==0){ console.log('ERROR in',f,lua.lua_tojsstring(L,-1)); process.exit(1);} }
