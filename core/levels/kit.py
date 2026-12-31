"""Writes the level files of City Traffic. README.md explains the rest."""
import math, random, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(HERE+'/../scenarios')
ALL = {}
BASE = 'build demolish lanes lights'.split()

def seg_dist(p, a, b):
    dx, dy = b[0]-a[0], b[1]-a[1]; l = dx*dx+dy*dy
    t = 0 if l == 0 else max(0, min(1, ((p[0]-a[0])*dx+(p[1]-a[1])*dy)/l))
    return math.hypot(a[0]+dx*t-p[0], a[1]+dy*t-p[1])

class Level:
    def __init__(s, key, title, place, story, tools='', target=42, delay=100, seed=7):
        s.key, s.title, s.place, s.story, s.target, s.delay, s.seed = key, title, place, story, target, delay, seed
        s.tools = BASE + tools.split() if not tools.startswith('=') else tools[1:].split()
        s.nodes, s.signals, s.roads, s.demand, s.blocks, s.waters, s.sale = {}, set(), [], [], [], [], set()
        ALL[key] = s
    def n(s, /, **k):
        for name, p in k.items(): s.nodes[name] = p
        return s
    def lights(s, *names): s.signals |= set(names); return s
    def r(s, a, b, lanes=1, speed=50, via=(), one=False, kind=''):
        s.roads.append((a, b, lanes, speed, list(via), one, kind)); return s
    def path(s, names, lanes=1, speed=50, one=False):
        names = names.split()
        for a, b in zip(names, names[1:]): s.r(a, b, lanes, speed, one=one)
        return s
    def grid(s, p, xs, ys, lanes=1, speed=40, skip=''):
        """Nodes p00.. (column, row) joined by streets; skip names streets to leave out, as "p00-p10"."""
        for i, x in enumerate(xs):
            for j, y in enumerate(ys): s.nodes[f'{p}{i}{j}'] = (x, y)
        skip = skip.split()
        for i in range(len(xs)):
            for j in range(len(ys)):
                for k, l in ((i+1, j), (i, j+1)):
                    a, b = f'{p}{i}{j}', f'{p}{k}{l}'
                    if b in s.nodes and k < len(xs) and l < len(ys) and a+'-'+b not in skip: s.r(a, b, lanes, speed)
        return s
    def d(s, a, b, there, back=None):
        s.demand.append((a, b, there))
        if back is None: back = there
        if back: s.demand.append((b, a, back))
        return s
    def block(s, *b): s.blocks.append(b); return s
    def home(s, *b): s.sale.add(b); return s.block(*b)   # For sale.
    def water(s, *p): s.waters.append(p); return s
    def lines(s):
        for a, b, lanes, _, via, one, kind in s.roads:
            pts = [s.nodes[a], *via, s.nodes[b]]
            half = lanes*3.5*(0.5 if one else 1)
            for p, q in zip(pts, pts[1:]): yield p, q, half, kind
    def room(s, b, gap):
        x1, y1, x2, y2 = b
        for i in range(9):
            for j in range(9):
                p = (x1+(x2-x1)*i/8, y1+(y2-y1)*j/8)
                for a, q, half, kind in s.lines():
                    if seg_dist(p, a, q) < half+gap-0.01: return False
                for w in s.waters:
                    if inside(p, w) or min(seg_dist(p, w[k], w[(k+1) % len(w)]) for k in range(len(w))) < 14: return False
        return all(x2+6 <= c[0] or c[2]+6 <= x1 or y2+6 <= c[1] or c[3]+6 <= y1 for c in s.blocks)
    def houses(s, count, gap=16, size=(50, 100), box=None, seed=1):
        """Scatters blocks where no road is."""
        rnd = random.Random(seed)
        xs = [p[0] for p in s.nodes.values()]; ys = [p[1] for p in s.nodes.values()]
        box = box or (min(xs)+30, min(ys)+30, max(xs)-30, max(ys)-30)
        for _ in range(count*60):
            if count == 0: break
            w, h = rnd.randint(*size), rnd.randint(*size)
            x, y = rnd.randint(int(box[0]), int(max(box[0]+1, box[2]-w))), rnd.randint(int(box[1]), int(max(box[1]+1, box[3]-h)))
            b = (x, y, x+w, y+h)
            if s.room(b, gap): s.blocks.append(b); s.sale.add(b); count -= 1
        return s
    def tight(s, a, b, depth=45, end=18, step=60):
        """Houses right along both sides of a straight level or upright road, so that it gets wider only for the price of them."""
        (x1, y1), (x2, y2) = s.nodes[a], s.nodes[b]
        half = next(l*3.5*(0.5 if one else 1) for p, q, l, _, _, one, _ in s.roads if {p, q} == {a, b})
        flat = abs(y1-y2) < 1
        lo, hi = (min(x1, x2)+end, max(x1, x2)-end) if flat else (min(y1, y2)+end, max(y1, y2)-end)
        m = y1 if flat else x1
        for side in (-1, 1):
            u, v = sorted((m+side*(half+3), m+side*(half+3+depth)))
            b = (lo, u, hi, v) if flat else (u, lo, v, hi)
            while not s.room(b, 2.9) and b[2]-b[0] > 25 and b[3]-b[1] > 25:
                b = (b[0]+4, b[1], b[2]-4, b[3]) if flat else (b[0], b[1]+4, b[2], b[3]-4)
            if s.room(b, 2.9): s.blocks.append(tuple(round(c) for c in b)); s.sale.add(s.blocks[-1])
        return s
    def idea(s, name):
        """A design in hand/ that the search starts from, because it hardly finds such a big one alone."""
        s.ideas = getattr(s, 'ideas', [])+[open(f'{HERE}/hand/{name}.txt').read()]; return s
    def text(s, scale=1.0, budget=None):
        f = lambda v: ('%.1f' % v).rstrip('0').rstrip('.')
        o = ['traffic-scenario 1', '# '+s.title+'. '+s.story, 'seed %d' % s.seed, 'target %g' % s.target, 'delay-limit %g' % s.delay, 'tools '+' '.join(s.tools)]
        if budget: o.append('budget %d %d %d' % budget)
        o.append('')
        for k, p in s.nodes.items(): o.append('node %s %s %s%s' % (k, f(p[0]), f(p[1]), ' signal' if k in s.signals else ''))
        o.append('')
        for a, b, lanes, speed, via, one, kind in s.roads:
            o.append('road %s %s lanes %d speed %d%s%s%s' % (a, b, lanes, speed, ' one-way' if one else '', ' '+kind if kind else '', ' via '+' '.join(f(p[0])+' '+f(p[1]) for p in via) if via else ''))
        o.append('')
        for a, b, v in s.demand: o.append('demand %s %s %d' % (a, b, round(v*scale)))
        o.append('')
        for b in s.blocks: o.append(('house' if b in s.sale else 'block')+' %s' % ' '.join(f(c) for c in b))
        for w in s.waters: o.append('water %s' % ' '.join(f(p[0])+' '+f(p[1]) for p in w))
        return '\n'.join(o)+'\n'

def inside(p, w):
    c = False; j = len(w)-1
    for i in range(len(w)):
        a, b = w[i], w[j]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0]: c = not c
        j = i
    return c

class FromFile:
    """A level drawn by hand: only its demand and budgets are changed. The original is kept in hand/."""
    def __init__(s, key, target=None, tools=None, start=84, most=2500000, free=False, scales=None):
        s.key, s.start, s.most, s.free = key, start, most, free
        if scales: s.scales = scales
        s.raw = open(os.path.join(HERE, 'hand', key+'.txt')).read()
        if tools: s.raw = re.sub(r'(?m)^tools .*', 'tools '+tools, s.raw)
        if target: s.raw = re.sub(r'(?m)^target .*', 'target %g' % target, s.raw)
        s.target = float(re.search(r'(?m)^target (\S+)', s.raw)[1]); s.tools = re.search(r'(?m)^tools (.*)', s.raw)[1].split()
        ALL[key] = s
    def text(s, scale=1.0, budget=None):
        t = re.sub(r'(?m)^(demand \S+ \S+) (\S+)', lambda m: '%s %d' % (m[1], round(float(m[2])*scale)), s.raw)
        if budget: t = re.sub(r'(?m)^budget .*', 'budget %d %d %d' % budget, t) if re.search(r'(?m)^budget ', t) else re.sub(r'(?m)^(tools .*)', r'\1'+'\nbudget %d %d %d' % budget, t)
        return t
