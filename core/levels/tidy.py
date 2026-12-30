"""python3 tidy.py [KEY...]: leaves out every line of the stored designs that the win doesn't need. The hints show these lines to the player."""
import sys, glob, os, re, tempfile
from concurrent.futures import ThreadPoolExecutor
from balance import S, many, kit
def judge(level, lines):
    with tempfile.NamedTemporaryFile('w', suffix='.txt') as f:
        f.write('\n'.join(lines)+'\n'); f.flush()
        return many([[S, level, '1e10', '0', 'from', f.name]])[0]
def tidy(path):
    key = re.sub(r'-\d+\.txt$', '', os.path.basename(path)); level = f'{kit.OUT}/{key}.txt'
    lines = [l for l in open(path).read().split('\n') if l and l[0] != '#']; best = judge(level, lines)
    if not best['won']: return f'{os.path.basename(path)} DOES NOT WIN'
    n = len(lines); i = n-1
    while i >= 0 and len(lines) > 1:
        r = judge(level, lines[:i]+lines[i+1:])
        if r['won'] and r['cost'] <= best['cost']: best = r; del lines[i]
        i -= 1
    if len(lines) == n: return
    open(path, 'w').write('# $%dk, %d%%\n' % (best['cost']/1000, best['cong'])+'\n'.join(lines)+'\n')
    return f'{os.path.basename(path)} {n} -> {len(lines)} lines, ${best["cost"]/1000:.0f}k'
if __name__ == '__main__':
    files = sorted(f for f in glob.glob(kit.OUT+'/solutions/*.txt') if not sys.argv[1:] or re.sub(r'-\d+\.txt$', '', os.path.basename(f)) in sys.argv[1:])
    with ThreadPoolExecutor(4) as pool:
        for r in pool.map(tidy, files):
            if r: print(r, flush=True)
