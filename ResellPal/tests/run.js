const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const dir=process.argv[2];
const files=fs.readFileSync(path.join(dir,'ResellPal.toc'),'utf8').split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function load(name,src,args){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(args){lua.lua_pushstring(L,to_luastring('ResellPal'));lua.lua_getglobal(L,to_luastring('NS'));n=2;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
load('mock.lua',fs.readFileSync('mock.lua','utf8'));
load('ns','NS = {}');
for(const f of files) load(f,fs.readFileSync(path.join(dir,f),'utf8'),true);
lua.lua_pushjsfunction(L,L2=>{const n=lua.lua_gettop(L2);const a=[];for(let i=1;i<=n;i++){lauxlib.luaL_tolstring(L2,i);a.push(lua.lua_tojsstring(L2,-1));lua.lua_pop(L2,1);}console.log(a.join(' '));return 0;});
lua.lua_setglobal(L,to_luastring('out'));
load('test.lua',fs.readFileSync('test.lua','utf8'));
if(process.env.DBG) load("dbg",fs.readFileSync(process.env.DBG,"utf8"));
