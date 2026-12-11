const fs=require('fs');const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function load(name,src,addon){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(addon){lua.lua_pushstring(L,to_luastring(addon));lua.lua_getglobal(L,to_luastring('NS_'+addon));n=2;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
lua.lua_pushjsfunction(L,L2=>{const n=lua.lua_gettop(L2);const a=[];for(let i=1;i<=n;i++){lauxlib.luaL_tolstring(L2,i);a.push(lua.lua_tojsstring(L2,-1));lua.lua_pop(L2,1);}console.log(a.join(' '));return 0;});
lua.lua_setglobal(L,to_luastring('out'));
lua.lua_pushjsfunction(L,L2=>{const addon=lua.lua_tojsstring(L2,1);load('PalKit.lua('+addon+')',fs.readFileSync(process.argv[2],'utf8'),addon);return 0;});
lua.lua_setglobal(L,to_luastring('LoadKit'));
load('mock.lua',fs.readFileSync('/home/user/work/AddOns/CashPal/tests/mock.lua','utf8'));
load('test.lua',fs.readFileSync('test.lua','utf8'));
