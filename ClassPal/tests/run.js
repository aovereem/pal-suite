// node run.js <addonDir> [test.lua]: mock.lua, then the addon's files in .toc order
// (each gets "ClassPal", NS as ...), then the test file.
const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const dir=process.argv[2]||path.join(__dirname,'..');
const files=fs.readFileSync(path.join(dir,'ClassPal.toc'),'utf8').split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function load(name,src,args){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(args){lua.lua_pushstring(L,to_luastring('ClassPal'));lua.lua_getglobal(L,to_luastring('NS'));n=2;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
lua.lua_pushjsfunction(L,L2=>{const n=lua.lua_gettop(L2);const a=[];for(let i=1;i<=n;i++){lauxlib.luaL_tolstring(L2,i);a.push(lua.lua_tojsstring(L2,-1));lua.lua_pop(L2,1);}console.log(a.join(' '));return 0;});
lua.lua_setglobal(L,to_luastring('out'));
load('mock.lua',fs.readFileSync(path.join(__dirname,'mock.lua'),'utf8'));
load('ns','NS = {}');
for(const f of files) load(f,fs.readFileSync(path.join(dir,f),'utf8'),true);
const tf=process.argv[3]||'test.lua'; load(tf,fs.readFileSync(path.join(__dirname,tf),'utf8'));
