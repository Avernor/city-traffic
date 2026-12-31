"""python3 shortspan.py [KEY...]: a bridge or tunnel costs several times what a road does, so in the stored designs this replaces
as much of each as it can by normal road, or all of it, as long as the design still wins. Stores the cheaper design as a new one."""
import re, glob, os, sys, math, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
from balance import S, kit
from cheaper import store, price
LINE = re.compile(r'build (\S+ \d) (bridge|tunnel) (.*)')
def test(f, design):
    with tempfile.NamedTemporaryFile('w', suffix='.txt') as t:
        t.write('\n'.join(design)+'\n'); t.flush()
        o = subprocess.run([S, f, '1e10', '0', 'from', t.name], capture_output=True, text=True); o = o.stdout+o.stderr
    m = re.search(r'WON \$(\d+)k, congestion (\d+)', o)
    return m and 'not possible' not in o and {'design': design, 'cost': int(m[1])*1000, 'cong': int(m[2])}
def piece(points, a, b):
    """The part of a line between two distances from its start."""
    out, at = [], 0
    for p, q in zip(points, points[1:]):
        d = math.dist(p, q); on = lambda x: (p[0]+(q[0]-p[0])*(x-at)/d, p[1]+(q[1]-p[1])*(x-at)/d)
        if a < at+d and b > at: out += [on(max(a, at)), on(min(b, at+d))]
        at += d
    return ' '.join('%d %d' % (round(x), round(y)) for i, (x, y) in enumerate(out) if not i or out[i] != out[i-1])
def shorter(f, design, step=20):
    """The first win with one stretch of a bridge or tunnel turned into road, the longest stretch first."""
    tries = []
    for i, line in enumerate(design):
        m = LINE.match(line)
        if not m: continue
        v = list(map(float, m[3].split())); points = list(zip(v[::2], v[1::2])); L = sum(map(math.dist, points, points[1:]))
        cuts = [L*k/round(L/step) for k in range(round(L/step)+1)]
        for a in cuts:
            for b in cuts:
                if b-a < 2*step or 0 < a < 60 or 0 < L-b < 60: continue
                parts = [(m[2]+' ', 0, a), ('', a, b), (m[2]+' ', b, L)]
                new = [f'build {m[1]} {kind}{piece(points, x, y)}' for kind, x, y in parts if y > x]
                tries.append((a-b, design[:i]+new+design[i+1:]))
    tries.sort(key=lambda t: t[0])
    with ThreadPoolExecutor(4) as e:
        for k in range(0, len(tries), 8):
            won = [w for w in e.map(lambda t: test(f, t[1]), tries[k:k+8]) if w]
            if won: return min(won, key=lambda w: w['cost'])
if __name__ == '__main__':
    for p in sorted(glob.glob(f'{kit.OUT}/solutions/*.txt')):
        k = os.path.basename(p).rsplit('-', 1)[0]; design = [l for l in open(p).read().split('\n') if l and l[0] != '#']
        if (sys.argv[1:] and k not in sys.argv[1:]) or not any(LINE.match(l) for l in design): continue
        win = None
        while (w := shorter(f'{kit.OUT}/{k}.txt', design)) and (not win or w['cost'] < win['cost']): win = w; design = w['design']
        print(os.path.basename(p), price(p)//1000, '->', win and win['cost']//1000, win and win['design'], flush=True)
        known = [[l for l in open(q).read().split('\n') if l and l[0] != '#'] for q in glob.glob(f'{kit.OUT}/solutions/{k}-*.txt')]
        if win and win['cost'] < price(p) and win['design'] not in known: store(k, win)
