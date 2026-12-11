// Smoke test: mock WoW API, load StatsPal's toc files, run test.lua.
const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const dir=process.argv[2]||path.join(__dirname,'..');
const files=fs.readFileSync(path.join(dir,'StatsPal.toc'),'utf8').split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function load(name,src,args){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(args){lua.lua_pushstring(L,to_luastring('StatsPal'));lua.lua_getglobal(L,to_luastring('NS'));n=2;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
load('mock.lua',fs.readFileSync(path.join(__dirname,'mock.lua'),'utf8'));
load('ns','NS = {}');
for(const f of files) load(f,fs.readFileSync(path.join(dir,f),'utf8'),true);
load('test.lua',fs.readFileSync(path.join(__dirname,'test.lua'),'utf8'));
