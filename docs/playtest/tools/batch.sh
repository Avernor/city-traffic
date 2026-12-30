# batch.sh FILE: levels separated by "= key [difficulty]", run on four games at once
cd /tmp/play; python3 - "$1" <<'P'
import sys,subprocess,re
from concurrent.futures import ThreadPoolExecutor
import queue
q=queue.Queue(); [q.put(f"s{i}") for i in range(4)]
bl=[b.split("\n",1) for b in re.split(r"^= ",open(sys.argv[1]).read(),flags=re.M)[1:]]
def run(b):
    i=q.get()
    try: return subprocess.run(["python3","/tmp/play/pl.py",i,*b[0].split()],input=b[1],capture_output=True,text=True).stdout
    finally: q.put(i)
with ThreadPoolExecutor(4) as e:
    for r in e.map(run,bl): print(re.sub(r"\| Change the roads.*","",r))
P
