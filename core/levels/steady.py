"""python3 steady.py KEY...: takes a few cars out of levels whose stored wins hold only by luck, until the designs also win on other
days. Keeps the most cars with which the level is still a jam, and prints what still doesn't win."""
import sys, glob, os, re
from balance import S, SOL, TMP, many, kit
for key in sys.argv[1:]:
    path = f'{kit.OUT}/{key}.txt'; text = open(path).read(); target = float(re.search(r'(?m)^target (\S+)', text)[1])
    sols = sorted(glob.glob(f'{SOL}/{key}-*.txt')); best = None
    for by in (1, .97, .94, .91, .88, .85):
        f = f'{TMP}/{key}-steady.txt'; t = re.sub(r'(?m)^(demand \S+ \S+) (\d+)', lambda m: f'{m[1]} {round(int(m[2])*by)}', text); open(f, 'w').write(t)
        r = many([[S, f, '0', '0']]+[[S, f, '1e10', '0', 'from', s] for s in sols])
        if r[0]['won'] or r[0]['cong'] < target+12 or r[0]['before'] < target: break
        good = [s for s, x in zip(sols, r[1:]) if x['won']]
        if good and (best is None or len(good) > len(best[2])): best = by, t, good
        if len(good) == len(sols): break
    if not best: print(key, 'nothing holds'); continue
    open(path, 'w').write(best[1]); print(key, 'x', best[0], 'holds', [os.path.basename(s) for s in best[2]], 'of', len(sols), flush=True)
