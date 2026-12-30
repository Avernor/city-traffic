"""python3 harder.py KEY FACTOR SECONDS: more cars in a level that a single cheap change wins. Starts from its stored wins, keeps the new ones."""
import sys, glob, os, re
from balance import S, SOL, TMP, many, kit, kinds
key, by, secs = sys.argv[1], float(sys.argv[2]), sys.argv[3]
path = f'{kit.OUT}/{key}.txt'; old = open(path).read(); lv = kit.ALL[key]
text = re.sub(r'(?m)^(demand \S+ \S+) (\d+)', lambda m: f'{m[1]} {round(int(m[2])*by)}', old)
f = f'{TMP}/{key}-harder.txt'; open(f, 'w').write(text); sols = sorted(glob.glob(f'{SOL}/{key}-*.txt'))
mine = [many([[S, f, '1e10', '0', 'from', s]])[0] for s in sols]
print('still win:', [(os.path.basename(s), m['won'], m['cong']) for s, m in zip(sols, mine)], flush=True)
wins = [m for m in mine if m['won']]
for turn in range(2):
    wins += [w for w in many([[S, f, str(lv.most), secs, 'seed', str(60+4*turn+i), 'from', sols[i % len(sols)]] for i in range(4)]) if w['won']]
wins.sort(key=lambda w: w['cost'])
for w in wins: print('   won %4dk %3d%% %d lines %s' % (w['cost']/1000, w['cong'], len(w['design']), '+'.join(sorted(kinds(w['design'])))))
if not wins: sys.exit('no win, nothing changed')
open(path, 'w').write(text)
for s in sols: os.remove(s)
for i, w in enumerate(wins): open(f'{SOL}/{key}-{i+1}.txt', 'w').write('# $%dk, %d%%\n' % (w['cost']/1000, w['cong'])+'\n'.join(w['design'])+'\n')
