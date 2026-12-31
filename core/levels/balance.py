"""python3 balance.py KEY...: scales the demand so that the start jams, looks for wins of different kinds, sets budgets,
and writes the level and its solutions."""
import re, sys, json, subprocess, os, importlib, glob
sys.path.insert(0, os.path.dirname(__file__))
import kit, tempfile
import country_and_old, water_and_business, seasons_roads_city, by_hand   # they fill kit.ALL
S = os.path.normpath(kit.HERE+'/../../build/core/traffic_search')
TMP = tempfile.gettempdir()+'/traffic-levels'; os.makedirs(TMP, exist_ok=True)
SOL = kit.OUT+'/solutions'; os.makedirs(SOL, exist_ok=True)

def many(jobs, width=4):
    out = [None]*len(jobs); run = []; todo = list(enumerate(jobs))
    while todo or run:
        while todo and len(run) < width:
            i, j = todo.pop(0); run.append((i, subprocess.Popen(j, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)))
        i, p = run.pop(0); out[i] = p.communicate()[0]
    return [parse(o) for o in out]
def parse(o):
    lines = o.strip().split('\n')
    k = next((i for i, l in enumerate(lines) if l.startswith(('WON', 'lost'))), None)
    if k is None: raise SystemExit('search failed: '+o)
    w = lines[k].replace(',', '').split()
    return dict(won=w[0] == 'WON', cost=float(w[1][1:-1])*1000, cong=float(w[3]), score=float(w[5]), least=float(w[9]), before=float((re.search(r'shows (-?\d+)', o) or [0, 0])[1]), design=[l for l in lines[k+1:] if l[0] != '#'], dial=lines[-1] if lines[-1][0] == '#' else '')
def kinds(d):
    k = set()
    for l in d:
        w = l.split()
        if w[0] == 'build': k.add('bridge' if 'bridge' in w else 'tunnel' if 'tunnel' in w else 'build')
        elif w[0] == 'lanes': k.add('one-way' if 'one-way' in w else 'widen')
        elif w[0] == 'junction': k.add('no-left' if 'no-left' in w else 'signs' if 'longer' in w else w[3])
        else: k.add(w[0])
    return k
def nice(v):
    step = 5000 if v < 100e3 else 10000 if v < 300e3 else 50000
    return int(-(-v//step)*step)

def balance(key, secs):
    lv = kit.ALL[key]; secs *= getattr(lv, 'patience', 1); ideas = []
    for i, text in enumerate(getattr(lv, 'ideas', [])):
        f = f'{TMP}/{key}-idea{i}.txt'; open(f, 'w').write(text); ideas.append(['from', f])
    if getattr(lv, 'big', False):   # from the other end: widen everything, then see what can be left out
        inner = [(lv.nodes[a], lv.nodes[b], one) for a, b, lanes, _, via, one, _ in lv.roads if lanes == 1 and not via and not one]
        wide = ''.join('lanes %d %d two-way 2\n' % ((a[0]+b[0])/2, (a[1]+b[1])/2) for a, b, _ in inner)
        free = ''.join('junction %d %d give-way\n' % lv.nodes[n] for n in lv.signals)
        for text in [wide, wide+free]+[wide+free+i for i in getattr(lv, 'ideas', [])]:
            f = f'{TMP}/{key}-idea{len(ideas)}.txt'; open(f, 'w').write(text); ideas.append(['from', f])
    path = f'{TMP}/{key}.txt'
    def write(scale): open(path, 'w').write(lv.text(scale)); return path
    lo_free = 0
    scales = getattr(lv, 'scales', [1.0, 0.85, 1.15, 0.7, 1.35, 0.55, 1.6])
    def look(scales):
        files = []
        for s in scales:
            f = f'{TMP}/{key}-{s}.txt'; open(f, 'w').write(lv.text(s)); files.append(f)
        return dict(zip(scales, many([[S, f, '1', '0'] for f in files])))
    seen = look(scales); order = sorted(scales)
    seen.update(look([round((x+y)/2, 3) for x, y in zip(order, order[1:])]))
    ok = [(abs(r['cong']-lv.start), s) for s, r in seen.items() if not r['won'] and lv.target+18 <= r['cong'] < 97 and r['least'] > lv.target+8 and r['before'] >= lv.target+5]
    print('   opens', {s: r['before'] for s, r in sorted(seen.items())})
    print(key, 'start', {s: int(seen[s]['cong']) for s in sorted(seen)}, flush=True)
    if not ok: print('   NOT A JAM'); return
    big = str(lv.most)
    for _, scale in sorted(ok)[:5]:   # the nearest demand that nobody can solve for nothing and somebody can solve
        write(scale); start = seen[scale]
        probe = many([[S, path, big, str(secs/2), 'seed', str(4+i)]+more for i, more in enumerate((ideas+[[]]*4)[:max(4, len(ideas))])])
        if min(t['score'] for t in probe) > 8: print('   at', scale, 'hopeless', flush=True); continue
        good = min(probe, key=lambda t: t['score']); f = f'{TMP}/{key}-good.txt'; open(f, 'w').write('\n'.join(good['design'])+'\n')
        first = many([[S, path, '1000', str(secs/3)]]+[[S, path, big, str(secs), 'seed', str(i)]+(['from', f] if i != 3 else []) for i in (1, 2, 3)])
        free, tries = first[0], first[1:]
        if min(t['cost'] if t['won'] else 1e9 for t in tries+probe) < 5000: free = min((t for t in tries+probe if t['won']), key=lambda t: t['cost'])
        if (not free['won'] or lv.free) and any(t['won'] for t in tries): break
        print('   at', scale, 'FREE WIN '+str(free['design']) if free['won'] else 'no win', min((t['score'], t['cost'], t['cong']) for t in tries), flush=True)
    else: return
    wins = [w for w in tries+probe if w['won']]
    # Other kinds of wins: without the kinds of the cheapest one.
    if wins:
        c = min(wins, key=lambda w: w['cost'])
        tools = {'build': 'build', 'bridge': 'bridge', 'tunnel': 'tunnel', 'widen': 'lanes', 'one-way': 'one-way', 'lights': 'lights', 'give-way': 'lights', 'roundabout': 'roundabout', 'signs': 'signs', 'no-left': 'signs'}
        out = sorted({tools[k] for k in kinds(c['design']) if k in tools} & set(lv.tools))
        more = many([[S, path, big, str(secs), 'seed', str(9+i), 'without', t] for i, t in enumerate(out[:4])])
        wins += [w for w in more if w['won']]
    wins.sort(key=lambda w: w['cost'])
    for w in wins: print('   won %4dk %3d%% %s %s' % (w['cost']/1000, w['cong'], '+'.join(sorted(kinds(w['design']))), w['dial'][16:]))
    print('   scale %s start %d free %d (%s)' % (scale, start['cong'], free['cong'], 'WON' if free['won'] else 'lost'))
    if not wins: print('   NO WIN, best', [(t['score'], t['cost'], t['cong']) for t in tries]); return
    c1 = max(wins[0]['cost'], 10e3)
    different = [w for w in wins if kinds(w['design']) != kinds(wins[0]['design'])]
    c2 = different[0]['cost'] if different else c1
    hard = nice(max(c1*1.25+10e3, min(c2*1.05, c1*2.2)))
    normal = nice(max(hard*1.5, min(c2*1.2, hard*2.2))); easy = nice(max(normal*1.6, normal+50e3))
    open(f'{kit.OUT}/{key}.txt', 'w').write(lv.text(scale, (easy, normal, hard)))
    for old in glob.glob(f'{SOL}/{key}-*.txt'): os.remove(old)
    kept = []
    for w in wins:
        if w['cost'] > easy or any(kinds(w['design']) == kinds(k['design']) and abs(w['cost']-k['cost']) < 1 for k in kept): continue
        kept.append(w)
        open(f'{SOL}/{key}-{len(kept)}.txt', 'w').write('# $%dk, %d%%\n' % (w['cost']/1000, w['cong'])+'\n'.join(w['design'])+'\n')
    import town; town.fill(key)
    print('   budgets', easy//1000, normal//1000, hard//1000, ' solutions', len(kept), flush=True)

if __name__ == '__main__':
    if sys.argv[2:] == ['new']: sys.argv[2:] = [k for k in kit.ALL if not os.path.exists(f'{kit.OUT}/{k}.txt')]
    secs = float(sys.argv[1])
    for k in sys.argv[2:]:
        try: balance(k, secs)
        except SystemExit as e: print(k, e, flush=True)
