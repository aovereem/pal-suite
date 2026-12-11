// Offline test for ErrorPal: node run.js <path to !ErrorPal> (needs the fengari npm package)
const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const dir=process.argv[2]||'..';
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
lua.lua_pushjsfunction(L,L2=>{const n=lua.lua_gettop(L2);const a=[];for(let i=1;i<=n;i++){lauxlib.luaL_tolstring(L2,i);a.push(lua.lua_tojsstring(L2,-1));lua.lua_pop(L2,1);}console.log(a.join(' '));return 0;});
lua.lua_setglobal(L,to_luastring('out'));
function load(name,src,arg){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(arg){lua.lua_pushstring(L,to_luastring(arg));n=1;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
load('mock.lua',fs.readFileSync(path.join(__dirname,'mock.lua'),'utf8'));
load('ErrorPal.lua',fs.readFileSync(path.join(dir,'ErrorPal.lua'),'utf8'),'!ErrorPal');
load('test.lua',fs.readFileSync(path.join(__dirname,'test.lua'),'utf8'));
