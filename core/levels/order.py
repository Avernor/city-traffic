"""python3 order.py: writes the list of levels in app/levels.gd, in playing order. Levels without a scenario file are left out."""
import os, re
import balance, kit
CHAPTERS = [
 ('Country roads', 'village redlights sideroad morning stagger funnel ladder hamlet estate'),
 ('Old streets', 'junction square school greenwave noleft oldtown container alleys priority'),
 ('Round and round', 'fiveways ribbon doubles wrongway skilift oasis hospital'),
 ('Water', 'causeway ferry island canal oldnew frozen locks river'),
 ('Business', 'shift stadium mall airport rails border'),
 ('Four seasons', 'leaves shortcut harvest promenade pass citadel'),
 ('Fast roads', 'lanedrop slip dumbbell beltway weave toofar clover'),
 ('The big city', 'neon boulevard nightshift downtown riverside games capital'),
]
HAND = {
 'village': ('One lane for all', 'village', 'Two village roads, and a single narrow lane that joins them. Everybody has to squeeze through it.'),
 'junction': ('The crossroads', 'junction', 'Every morning this old town jams at its one crossing. The houses stand close.'),
 'estate': ('One way out', 'estate', 'Four hundred families, one exit, and a busy road in front of it.'),
 'oldtown': ('Narrow streets', 'oldtown', 'Nothing can get wider here. But two narrow streets can share the work if each goes only one way.'),
 'fiveways': ('Star square', 'fiveways', 'Five streets meet, and each waits for the four others.'),
 'river': ('The old bridge', 'river', 'Half the town lives on one bank and works on the other. There is one bridge.'),
}
if __name__ == '__main__':
    app = kit.HERE+'/../../app/levels.gd'; seen = {'build', 'demolish', 'lanes', 'lights'}; out = []; n = 0; missing = []
    for chapter, keys in CHAPTERS:
        first = True
        for key in keys.split():
            f = f'{kit.OUT}/{key}.txt'
            if not os.path.exists(f) or (key != 'junction' and not os.path.exists(f'{kit.OUT}/solutions/{key}-1.txt')): missing.append(key); continue
            title, place, story = HAND.get(key) or (kit.ALL[key].title, kit.ALL[key].place, kit.ALL[key].story)
            tools = re.search(r'(?m)^tools (.*)', open(f).read())[1].split()
            new = [t for t in tools if t not in seen][:1]; seen |= set(new); n += 1
            head = f'"chapter": "{chapter}", ' if first else ''; first = False
            line = f'\t{{{head}"key": "{key}", "title": "{title}", "place": "{place}",'
            if new: line += f' "new": "{new[0]}",'
            if key == 'village': line += ' "lesson": [Vector2(-170, -190), Vector2(170, -190)],'
            out.append(line+f'\n\t\t"story": "{story}"}},')
    known = set(' '.join(k for _, k in CHAPTERS).split())
    print(n, 'levels; missing', missing, '; not in a chapter', set(kit.ALL)-known)
    s = open(app).read(); a = s.index('const ALL: Array[Dictionary] = [\n')+len('const ALL: Array[Dictionary] = [\n'); b = s.index(']\nconst FREE')
    open(app, 'w').write(s[:a]+'\n'.join(out)+'\n'+s[b:])
