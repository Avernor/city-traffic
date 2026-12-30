"""python3 more.py SECONDS [KEY...]: looks for a second kind of win in levels that have only one stored, leaving out its tools one by one."""
import sys, re, glob
from balance import S, many, kinds, kit
secs, keys = sys.argv[1], sys.argv[2:]
TOOL = {'widen': 'lanes', 'give-way': 'lights', 'no-left': 'signs'}
for k in keys:
    f = f'{kit.OUT}/{k}.txt'; t = open(f).read(); tools = re.search(r'(?m)^tools (.*)', t)[1].split()
    sol = sorted(glob.glob(f'{kit.OUT}/solutions/{k}-*.txt')); first = open(sol[0]).read().split('\n')
    cost = int(re.search(r'\$(\d+)k', first[0])[1])*1000; have = kinds([l for l in first[1:] if l and l[0] != '#'])
    out = sorted({TOOL.get(x, x) for x in have} & set(tools)); jobs = []
    for i in range(4): jobs.append([S, f, str(max(6.4*cost, 60000)), secs, 'seed', str(20+i), 'without', out[i % len(out)]])
    wins = sorted((w for w in many(jobs) if w['won'] and kinds(w['design']) != have and w['cost'] >= 1000), key=lambda w: w['cost'])
    print(k, sorted(have), cost//1000, '->', [(w['cost']//1000, sorted(kinds(w['design']))) for w in wins], flush=True)
    if wins: open(f'{kit.OUT}/solutions/{k}-{len(sol)+1}.txt', 'w').write('# $%dk, %d%%\n' % (wins[0]['cost']/1000, wins[0]['cong'])+'\n'.join(wins[0]['design'])+'\n')
