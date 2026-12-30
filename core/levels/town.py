"""python3 town.py [KEY...]: fills the levels with houses for sale along their streets, clear of junctions and of what the stored designs build.
The building that the app makes the level's landmark is not for sale."""
import sys, os, re, glob, random, math
from kit import OUT, HERE, seg_dist, inside
LANDMARKS = {m[1]: (m[2], float(m[3]), float(m[4])) for m in re.finditer(r'"(\w+)": \["(\w+)", Vector2\((\S+), (\S+)\)\]', open(HERE+'/../../app/landmarks.gd').read())}
def keep_landmark(key, text):
    if key not in LANDMARKS: return text
    kind, x, y = LANDMARKS[key]
    if kind == 'mountains': return text.replace('\nhouse ', '\nblock ')
    lines = re.findall(r'(?m)^(?:block|house) .*', text)
    if not lines: return text
    def away(l): v = [float(c) for c in l.split()[1:]]; return math.dist(((v[0]+v[2])/2, (v[1]+v[3])/2), (x, y))
    near = min(lines, key=away)
    return text.replace(near, near.replace('house', 'block'))
MARK = '# More houses, which only fill the town.'
def fill(key):
    f = f'{OUT}/{key}.txt'; text = open(f).read().split(MARK)[0].rstrip('\n')+'\n'
    nodes = {m[1]: (float(m[2]), float(m[3])) for m in re.finditer(r'(?m)^node (\S+) (\S+) (\S+)', text)}
    segs, degree = [], {}
    for m in re.finditer(r'(?m)^road (\S+) (\S+) lanes (\d)(.*)', text):
        via = [float(v) for v in m[4].split(' via ')[1].split()] if ' via ' in m[4] else []
        line = [nodes[m[1]], *zip(via[::2], via[1::2]), nodes[m[2]]]
        half = int(m[3])*3.5*(.5 if 'one-way' in m[4] else 1)
        for a in m[1], m[2]: degree[a] = degree.get(a, 0)+1
        segs += [(p, q, half, int(re.search(r'speed (\d+)', m[4])[1])) for p, q in zip(line, line[1:])]
    keep = [((-170, -190), (170, -190))] if key == 'village' else []   # the road that the guide shows
    for s in glob.glob(f'{OUT}/solutions/{key}-*.txt'):
        for m in re.finditer(r'(?m)^build (?:two|one)-way (\d)(?: bridge| tunnel)? (.*)', open(s).read()):
            v = [float(x) for x in m[2].split()]; p = list(zip(v[::2], v[1::2])); keep += list(zip(p, p[1:]))
    blocks = [tuple(float(v) for v in m[1].split()) for m in re.finditer(r'(?m)^(?:block|house) (.*)', text)]
    waters = []
    for m in re.finditer(r'(?m)^water (.*)', text): v = [float(x) for x in m[1].split()]; waters.append(list(zip(v[::2], v[1::2])))
    busy = [nodes[n] for n in degree if degree[n] > 2]
    rnd = random.Random(key); added = []
    def ok(b):
        pts = [(b[0]+(b[2]-b[0])*i/4, b[1]+(b[3]-b[1])*j/4) for i in range(5) for j in range(5)]
        if any(b[0]-9 < c[2] and c[0]-9 < b[2] and b[1]-9 < c[3] and c[1]-9 < b[3] for c in blocks+added): return False
        for p in pts:
            if any(seg_dist(p, a, q) < h+13 for a, q, h, _ in segs) or any(seg_dist(p, a, q) < 30 for a, q in keep): return False
            if any(math.dist(p, c) < 62 for c in busy): return False
            if any(inside(p, w) or min(seg_dist(p, w[k], w[k-1]) for k in range(len(w))) < 14 for w in waters): return False
        return True
    streets = [s for s in segs if s[3] < 80]
    total = sum(math.dist(s[0], s[1]) for s in streets); want = min(60, int(total/75))
    for _ in range(want*40):
        if len(added) >= want or not streets: break
        a, q, h, _s = rnd.choices(streets, [math.dist(s[0], s[1])+1 for s in streets])[0]
        l = math.dist(a, q) or 1; t = rnd.random(); side = rnd.choice((-1, 1)); row = rnd.choice((0, 0, 1))
        w, d = rnd.randint(34, 78), rnd.randint(34, 70); off = side*(h+16+row*75+max(w, d)/2*0.9)
        x, y = a[0]+(q[0]-a[0])*t-(q[1]-a[1])/l*off, a[1]+(q[1]-a[1])*t+(q[0]-a[0])/l*off
        b = (round(x-w/2), round(y-d/2), round(x+w/2), round(y+d/2))
        if ok(b): added.append(b)
    open(f, 'w').write(keep_landmark(key, text+'\n'+MARK+'\n'+''.join('house %d %d %d %d\n' % b for b in added)))
    return len(blocks), len(added)
if __name__ == '__main__':
    keys = sys.argv[1:] or sorted({os.path.basename(f).rsplit('-', 1)[0] for f in glob.glob(OUT+'/solutions/*.txt')})
    for k in keys:
        if k != 'junction': print(k, *fill(k), end='; ')
    print()
