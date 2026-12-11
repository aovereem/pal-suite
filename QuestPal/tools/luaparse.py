# Minimal Lua table-literal reader. Parses data; never executes anything.
import re
RM={1:1,2:2,3:4,4:8,5:16,6:32,7:64,8:128,9:256,95:4294967296,96:8589934592}
RACE={'NONE':0,'HUMAN':1,'ORC':2,'DWARF':4,'NIGHT_ELF':8,'UNDEAD':16,'TAUREN':32,'GNOME':64,'TROLL':128,'GOBLIN':256,
 'SKYBORNE_ALLIANCE':RM[95],'SKYBORNE_HORDE':RM[96]}
RACE['ALL_ALLIANCE']=1+4+8+64+RM[95]; RACE['ALL_HORDE']=2+16+32+128+RM[96]
CLASS={'NONE':0,'WARRIOR':1,'PALADIN':2,'HUNTER':4,'ROGUE':8,'PRIEST':16,'DEATH_KNIGHT':32,'SHAMAN':64,'MAGE':128,'WARLOCK':256,'MONK':512,'DRUID':1024,'ALL_CLASSES':1503}
TOK=re.compile(r'''\s+|--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[(.*?)\]\2\]|"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)'|0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+|[A-Za-z_][A-Za-z_0-9]*|\.\.|==|~=|<=|>=|[{}()\[\],;=+\-*/.:#<>%^]''',re.S)
def unesc(s):
    return re.sub(r'\\(.)', lambda m: {'n':'\n','t':'\t'}.get(m.group(1), m.group(1)), s)
def tokenize(src):
    out=[]; i=0; n=len(src)
    while i<n:
        m=TOK.match(src,i)
        if not m: raise SyntaxError('bad char %r at %d: %r'%(src[i],i,src[i:i+40]))
        t=m.group(0); i=m.end()
        if t[0].isspace() or t.startswith('--'): continue
        if m.group(3) is not None: out.append(('s',m.group(3).lstrip('\n')))
        elif m.group(4) is not None: out.append(('s',unesc(m.group(4))))
        elif m.group(5) is not None: out.append(('s',unesc(m.group(5))))
        elif re.match(r'0[xX]',t): out.append(('n',int(t,16)))
        elif t[0].isdigit() or (t[0]=='.' and len(t)>1):
            v=float(t); out.append(('n',int(v) if v==int(v) else v))
        elif re.match(r'[A-Za-z_]',t): out.append(('id',t))
        else: out.append(('op',t))
    return out
class P:
    def __init__(s,toks,env): s.t=toks; s.i=0; s.env=env
    def peek(s,k=0): return s.t[s.i+k] if s.i+k<len(s.t) else ('eof',None)
    def next(s): x=s.peek(); s.i+=1; return x
    def expect(s,v):
        x=s.next()
        if x[1]!=v: raise SyntaxError('expected %s got %r near %r'%(v,x,s.t[max(0,s.i-6):s.i+3]))
    def expr(s):
        v=s.unary()
        while s.peek()[0]=='op' and s.peek()[1] in ('+','-','*','..'):
            op=s.next()[1]; r=s.unary()
            if isinstance(v,(int,float)) and isinstance(r,(int,float)):
                v=v+r if op=='+' else v-r if op=='-' else v*r
            elif op=='..' and isinstance(v,str) and isinstance(r,str): v=v+r
            else: v=None
        return v
    def unary(s):
        if s.peek()==('op','-'): s.next(); v=s.unary(); return -v if isinstance(v,(int,float)) else None
        if s.peek()==('id','not'): s.next(); s.unary(); return None
        return s.postfix(s.primary())
    def postfix(s,v):
        while True:
            p=s.peek()
            if p==('op','['):
                s.next(); k=s.expr(); s.expect(']')
                v=v.get(k) if isinstance(v,dict) else None
            elif p==('op','('):
                s.next(); args=[]
                while s.peek()!=('op',')'):
                    args.append(s.expr())
                    if s.peek()==('op',','): s.next()
                s.next(); v=args[0] if args and isinstance(args[0],str) else None
            elif p==('op','.'):
                s.next(); k=s.next()[1]; v=v.get(k) if isinstance(v,dict) else None
            elif p==('op',':'):
                s.next(); s.next(); 
            else: return v
    def primary(s):
        k,v=s.next()
        if k in ('n','s'): return v
        if k=='id':
            if v=='nil': return None
            if v=='true': return True
            if v=='false': return False
            # dotted name resolution against env
            name=v
            while s.peek()==('op','.') and s.peek(1)[0]=='id':
                s.next(); name+='.'+s.next()[1]
            return s.env(name)
        if (k,v)==('op','{'): return s.table()
        if (k,v)==('op','('):
            e=s.expr(); s.expect(')'); return e
        raise SyntaxError('unexpected %r near %r'%((k,v),s.t[max(0,s.i-6):s.i+3]))
    def table(s):
        d={}; ai=1
        while s.peek()!=('op','}'):
            if s.peek()==('op','['):
                s.next(); key=s.expr(); s.expect(']'); s.expect('='); val=s.expr()
                if key is not None and val is not None: d[key]=val
            elif s.peek()[0]=='id' and s.peek(1)==('op','='):
                key=s.next()[1]; s.next(); val=s.expr()
                if val is not None: d[key]=val
            else:
                val=s.expr()
                if val is not None: d[ai]=val
                ai+=1
            if s.peek()[1] in (',',';'): s.next()
        s.next(); return d
ZONES={}
def make_env(questKeys, cls):
    def env(name):
        parts=name.split('.')
        last=parts[-1]
        if len(parts)>=2 and parts[-2] in ('questKeys','npcKeys','objectKeys','itemKeys'): return questKeys.get(last, last)
        if len(parts)>=2 and parts[-2]=='zoneIDs': return ZONES.get(last)
        if len(parts)>=2 and parts[-2] in ('raceIDs','raceKeys'): return RACE[last]
        if len(parts)>=2 and parts[-2] in ('classIDs','classKeys'): return CLASS[last]
        if len(parts)>=2 and parts[-2]=='specialFlags': return {'NONE':0,'REPEATABLE':1}.get(last)
        if name=='playerClass': return cls
        if name=='questKeys': return questKeys
        return None
    return env
def parse_table_at(src, start, env):
    toks=tokenize(src[start:])
    p=P(toks,env); p.expect('{'); return p.table()
