
import sys,subprocess,re
# pl.py INSTANCE LEVEL [difficulty]: high-level plays from stdin
inst,level=sys.argv[1:3]; diff=sys.argv[3] if len(sys.argv)>3 else "Normal"
out=[] if level=="-" else [f"goto {level}","wait 1",f"press {diff}","wait 1.6","press Menu","wait 0.4","press Start this level afresh","wait 1.2","press "+diff,"wait 1.6"]
n=0
for l in sys.stdin:
    a=l.split('#')[0].split()
    if not a: continue
    c=a[0]
    if c in "JLD" and len(c)==1:
        x,y=a[1:3]; o=" ".join(a[3:]) or dict(J='0',L='2 each',D='Remove')[c]
        out+=[f"see {x} {y} 2.5","notool",f"mtap {x} {y}","plan","option "+o]
    elif c=="W":
        x,y,o=a[1:]; out+=[f"see {x} {y} 2.5","notool",f"mtap {x} {y}","plan","way "+o]
    elif c=="B":
        p=[tuple(map(float,q.split(','))) for q in a[1:] if q[0]!='+']; f=[q for q in a[1:] if q[0]=='+']
        xs=[q[0] for q in p]; ys=[q[1] for q in p]; z=min(3,900/(max(xs)-min(xs)+1),250/(max(ys)-min(ys)+1))
        out+=[f"see {(max(xs)+min(xs))/2} {(max(ys)+min(ys))/2} {z}","tool build"]
        for q in f: out+=["press "+q[1:]] # +2 lanes / +One-way ...
        out+=["mdrag "+" ".join(f"{x} {y}" for x,y in p),"plan","press @yes"]
    elif c=="T": n+=1; out+=["notool","press Rush","wait 1","test","result"]
    elif c=="C": out+=["press Change the roads","wait 1"]
    elif c=="S": out+=["settle","float"]
    elif c=="U": out+=["press Undo"]
    else: out+=[l.strip()]
r=subprocess.run(["/tmp/play/p",inst],input="\n".join(out)+"\n",capture_output=True,text=True).stdout
print("==",level,diff); print(re.sub(r"\n+","\n",r))
