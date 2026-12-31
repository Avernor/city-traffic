"""python3 budgets.py: sets the budgets of every level but the first crossroads from its stored designs.
Hard holds the cheapest one with a quarter to spare (a tenth above a million), and a second kind of design where that costs up to 1.6 times as much.
Normal holds a second kind up to three times as much, and Easy up to six."""
import re, glob, os, sys
from balance import kinds, nice, kit
for f in sorted(glob.glob(kit.OUT+'/*.txt')):
    k = os.path.basename(f)[:-4]; t = open(f).read()
    if k == 'junction' or not re.search(r'(?m)^budget ', t): continue
    wins = []
    for s in glob.glob(f'{kit.OUT}/solutions/{k}-*.txt'):
        lines = open(s).read().split('\n'); wins.append((int(re.search(r'\$(\d+)k', lines[0])[1])*1000, kinds([l for l in lines[1:] if l and l[0] != '#'])))
    if not wins: continue
    wins.sort(key=lambda w: w[0]); c = max(wins[0][0], 10000)
    other = next((w[0] for w in wins[1:] if w[1] != wins[0][1]), None)
    hard = nice(max(c*(1.25 if c < 1e6 else 1.1)+10000, other*1.02 if other and other < 1.6*c else 0)); normal = nice(max(hard*1.5, other*1.02 if other and other < 3*c else 0)); easy = nice(max(normal*1.6, normal+50000, other*1.02 if other and other < 6.5*c else 0))
    t = re.sub(r'(?m)^budget .*', f'budget {easy} {normal} {hard}', t); open(f, 'w').write(t)
    paths = sorted(glob.glob(f'{kit.OUT}/solutions/{k}-*.txt'), key=lambda p: int(p.rsplit('-', 1)[1][:-4]))   # drop what no budget allows
    texts = [open(p).read() for p in paths]; texts = [x for x in texts if int(re.search(r'\$(\d+)k', x)[1])*1000 <= easy]
    for p in paths: os.remove(p)
    for i, x in enumerate(texts): open(f'{kit.OUT}/solutions/{k}-{i+1}.txt', 'w').write(x)
    if sum(w[0] <= hard for w in wins) < 2: print(k, hard//1000, [w[0]//1000 for w in wins])
