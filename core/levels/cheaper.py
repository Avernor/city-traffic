"""python3 cheaper.py SECONDS [KEY...]: looks for wins that cost at most three quarters of the cheapest one stored, again and again
until none is found, and stores them. Without a KEY: every level."""
import sys, re, glob, os
from balance import S, many, kit
from tidy import tidy
def best(k): return min(glob.glob(f'{kit.OUT}/solutions/{k}-*.txt'), key=price)
def price(p): return int(re.search(r'\$(\d+)k', open(p).read())[1])*1000
def store(k, w):
    n = 1+max(int(p.rsplit('-', 1)[1][:-4]) for p in glob.glob(f'{kit.OUT}/solutions/{k}-*.txt'))
    open(f'{kit.OUT}/solutions/{k}-{n}.txt', 'w').write('# $%dk, %d%%\n' % (w['cost']/1000, w['cong'])+'\n'.join(w['design'])+'\n')
    tidy(f'{kit.OUT}/solutions/{k}-{n}.txt')
if __name__ == '__main__':
    keys = sys.argv[2:] or sorted({os.path.basename(p).rsplit('-', 1)[0] for p in glob.glob(f'{kit.OUT}/solutions/*.txt')})
    for k in keys:
        f = f'{kit.OUT}/{k}.txt'; start = c = price(best(k))
        while c > 25000:
            wins = [w for w in many([[S, f, str(c*0.75), sys.argv[1], 'seed', str(40+i+c//1000)]+(['from', best(k)] if i < 2 else []) for i in range(4)]) if w['won'] and w['cost'] >= 5000]
            if not wins: break
            w = min(wins, key=lambda w: w['cost']); store(k, w); c = price(best(k))
        print(k, start//1000, '->', c//1000, flush=True)
