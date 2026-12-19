"""A small protobuf encoder and decoder driven by the .proto files: dict <-> bytes (proto3 JSON names or snake case)."""
import re,struct,glob,os
SC={"double":1,"float":5,"fixed64":1,"fixed32":5,"sfixed64":1,"sfixed32":5}
VAR={"int32","int64","uint32","uint64","sint32","sint64","bool"}
class P:
    def __init__(s,d):
        s.msg={};s.enum={}
        for f in glob.glob(os.path.join(d,"*.proto")):
            t=open(f,encoding="utf8").read(); t=re.sub(r"/\*.*?\*/","",t,flags=re.S); t=re.sub(r"//[^\n]*","",t)
            s.tok=re.findall(r'"(?:[^"\\]|\\.)*"|[\w.]+|[^\s\w]',t); s.i=0
            while s.i<len(s.tok):
                k=s.tok[s.i]
                if k in("message","enum"): s.block("")
                elif k in("extend","service"): s.skip()
                else:
                    while s.tok[s.i]!=";": s.i+=1
                    s.i+=1
    def skip(s):
        while s.tok[s.i]!="{": s.i+=1
        d=0
        while True:
            d+={"{":1,"}":-1}.get(s.tok[s.i],0); s.i+=1
            if d==0: return
    def block(s,pre):
        kind,name=s.tok[s.i],pre+s.tok[s.i+1]; s.i+=3
        if kind=="enum":
            e=s.enum[name]={}
            while s.tok[s.i]!="}":
                if s.tok[s.i] in("option","reserved"):
                    while s.tok[s.i]!=";": s.i+=1
                    s.i+=1; continue
                n=s.tok[s.i]; s.i+=2; v=s.tok[s.i]
                if v=="-": s.i+=1; v="-"+s.tok[s.i]
                e[n]=int(v,0)
                while s.tok[s.i]!=";": s.i+=1
                s.i+=1
        else:
            m=s.msg[name]={}; s.fields(m,name)
        s.i+=1
    def fields(s,m,name):
        while s.tok[s.i]!="}":
            k=s.tok[s.i]
            if k in("message","enum"): s.block(name+"."); continue
            if k=="oneof": s.i+=3; s.fields(m,name); s.i+=1; continue
            if k in("option","reserved"):
                while s.tok[s.i]!=";": s.i+=1
                s.i+=1; continue
            if k==";": s.i+=1; continue
            rep=k=="repeated"; s.i+=k in("repeated","optional")
            if s.tok[s.i]=="map":
                kt,vt=s.tok[s.i+2],s.tok[s.i+4]; s.i+=6; fn,no=s.tok[s.i],int(s.tok[s.i+2]); m[fn]=(no,"map",(kt,vt))
                s.msg[name+"."+fn+"#"]={"key":(1,kt,False),"value":(2,vt,False)}
            else: t,fn,no=s.tok[s.i],s.tok[s.i+1],int(s.tok[s.i+3]); m[fn]=(no,t,rep)
            while s.tok[s.i]!=";": s.i+=1
            s.i+=1
    def res(s,t,ctx):
        parts=ctx.split(".")
        for n in range(len(parts),-1,-1):
            q=".".join(parts[:n]+[t])
            if q in s.msg or q in s.enum: return q
        raise KeyError(t)
    @staticmethod
    def vi(n):
        n&=(1<<64)-1; o=bytearray()
        while True:
            b=n&127; n>>=7; o.append(b|(128 if n else 0))
            if not n: return bytes(o)
    def val(s,t,v,ctx):
        if t in SC: return SC[t],struct.pack("<d" if SC[t]==1 else "<f",float(v))
        if t in VAR: return 0,s.vi(int(v))
        if t in("string","bytes"): b=v.encode() if isinstance(v,str) else v; return 2,s.vi(len(b))+b
        q=s.res(t,ctx)
        if q in s.enum: return 0,s.vi(s.enum[q][v] if isinstance(v,str) else v)
        b=s.enc(q,v); return 2,s.vi(len(b))+b
    def enc(s,t,d):
        m=s.msg[t]; norm={k.replace("_","").lower():k for k in m}; o=bytearray()
        for k,v in d.items():
            if v is None: continue
            fn=norm[k.replace("_","").lower()]; no,ft,rep=m[fn]
            if ft=="map":
                for a,b in v.items():
                    x=s.enc(t+"."+fn+"#",{"key":a,"value":b}); o+=s.vi(no<<3|2)+s.vi(len(x))+x
            elif rep:
                if ft in SC or ft in VAR or (ft!="string" and ft!="bytes" and s.res(ft,t) in s.enum):
                    x=b"".join(s.val(ft,y,t)[1] for y in v)
                    if x: o+=s.vi(no<<3|2)+s.vi(len(x))+x
                else:
                    for y in v: w,x=s.val(ft,y,t); o+=s.vi(no<<3|w)+x
            else: w,x=s.val(ft,v,t); o+=s.vi(no<<3|w)+x
        return bytes(o)
    def dec(s,t,b):
        m={v[0]:(k,v[1],v[2]) for k,v in s.msg[t].items()}; i=0; d={}
        def vi(i):
            n=sh=0
            while True:
                c=b[i]; i+=1; n|=(c&127)<<sh; sh+=7
                if c<128: return n,i
        def sg(n): return n-(1<<64) if n>>63 else n
        while i<len(b):
            key,i=vi(i); no,w=key>>3,key&7
            if w==0: raw,i=vi(i)
            elif w==1: raw=b[i:i+8]; i+=8
            elif w==5: raw=b[i:i+4]; i+=4
            else: n,i=vi(i); raw=b[i:i+n]; i+=n
            if no not in m: continue
            k,ft,rep=m[no]
            if ft=="map":
                e=s.dec(t+"."+k+"#",raw); d.setdefault(k,{})[e.get("key",0)]=e.get("value"); continue
            if ft in SC:
                z=8 if SC[ft]==1 else 4; vs=[struct.unpack("<d" if z==8 else "<f",raw[j:j+z])[0] for j in range(0,len(raw),z)]
            elif ft in("string","bytes"): vs=[raw.decode("utf8","replace") if ft=="string" else raw]
            else:
                q=None if ft in VAR else s.res(ft,t)
                if q in s.msg and q is not None: vs=[s.dec(q,raw)]
                elif w==2:
                    vs=[];sb=raw;j=0
                    while j<len(sb):
                        n=sh=0
                        while True:
                            c=sb[j]; j+=1; n|=(c&127)<<sh; sh+=7
                            if c<128: break
                        vs.append(sg(n))
                else: vs=[sg(raw)]
            if rep: d.setdefault(k,[]).extend(vs)
            else: d[k]=vs[-1]
        return d
