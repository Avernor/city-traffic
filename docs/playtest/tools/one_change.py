import subprocess,re,sys,os
from concurrent.futures import ThreadPoolExecutor
S=next(os.path.join(d,"traffic_search") for d,_,f in os.walk("/tmp/w7") if "traffic_search" in f)
D="/tmp/w7/core/scenarios/"
keys=open('/tmp/play/keys').read().split()
os.makedirs("/tmp/ones",exist_ok=True)
jobs=[]
for n,k in enumerate(keys,1):
    if not 10<=n<=30: continue
    N={};R=[];C={}
    for l in open(D+k+".txt"):
        a=l.split()
        if a[:1]==["node"]: N[a[1]]=(float(a[2]),float(a[3])); C[a[1]]='signal' in l
        if a[:1]==["road"]: R.append((a[1],a[2],int(a[4]),'one-way' in l,'via' in l))
        if a[:1]==["budget"]: B=[int(x) for x in a[1:]]
        if a[:1]==["tools"]: T=a[1:]
    d=[]
    deg={}
    for a,b,w,o,v in R:
        deg[a]=deg.get(a,0)+1;deg[b]=deg.get(b,0)+1
        if v: continue
        x=(N[a][0]+N[b][0])/2;y=(N[a][1]+N[b][1])/2
        if not o: d.append(f"lanes {x:g} {y:g} two-way {w+1}")
    for j,c in deg.items():
        if c<3: continue
        x,y=N[j]
        if C[j] and 'lights' in T: d.append(f"junction {x:g} {y:g} give-way")
        if not C[j] and 'lights' in T: d.append(f"junction {x:g} {y:g} lights")
        if 'roundabout' in T: d.append(f"junction {x:g} {y:g} roundabout")
        if 'signs' in T: d.append(f"junction {x:g} {y:g} {'lights' if C[j] else 'give-way'} no-left")
    jobs+=[(n,k,B,x,i) for i,x in enumerate(d)]
def run(j):
    n,k,B,x,i=j; f=f"/tmp/ones/{k}{i}"; open(f,"w").write(x+"\n")
    try: o=subprocess.run([S,D+k+".txt",str(B[0]),"0","from",f],capture_output=True,text=True,timeout=60)
    except subprocess.TimeoutExpired: return j,"timeout"
    return j,(o.stdout+o.stderr)
if len(sys.argv)>1: print(len(jobs)); j,o=run(jobs[0]); print(j,o); sys.exit()
with ThreadPoolExecutor(4) as e:
    for (n,k,B,x,i),o in e.map(run,jobs):
        m=re.search(r'^WON (.*)',o,re.M)
        if m: print(n,k,B,x,m[1][:60])
        elif 'lost' not in o: print("??",k,x,o[:80].replace("\n"," "))
