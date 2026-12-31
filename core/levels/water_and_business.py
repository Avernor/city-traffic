from kit import Level
from country_and_old import L
O = 'one-way roundabout signs'
# ---- Water
l = L('ferry', 'The ferry has retired', 'river', 'The ferry is gone, and the whole town drives round by the one old bridge. Build a new one, and keep it short: a bridge costs three times as much as a road.', '=build demolish bridge', target=40, most=2500000)
l.water((-700, -60), (260, -60), (700, -100), (700, 60), (260, 60), (-700, 60))
l.n(west=(-440, -200), a=(-160, -200), b=(180, -200), east=(440, -200), sw=(-440, 200), c=(-160, 200), d=(180, 200), se=(440, 200), hill=(-160, -400), beach=(-160, 400), u=(330, -200), v=(330, 200))
l.path('west a b u east').path('sw c d v se').r('u', 'v', kind='bridge').r('hill', 'a').r('beach', 'c')
l.d('hill', 'beach', 182, 182).d('west', 'sw', 144, 144).d('west', 'se', 58).d('sw', 'east', 58).d('west', 'east', 58).houses(10)

l = L('canal', 'Behind the canal', 'river', 'A dead straight canal with three small bridges, and all traffic picks the middle one.', '=demolish lanes lights one-way roundabout signs', target=48, most=1200000)
l.water((-500, -18), (500, -18), (500, 18), (-500, 18))
X = (-220, 0, 220)
for i, x in enumerate(X): l.n(**{'n%d' % i: (x, -70), 's%d' % i: (x, 70)}); l.r('n%d' % i, 's%d' % i, 1, 30 if i != 1 else 50, kind='bridge')
l.path('n0 n1 n2').path('s0 s1 s2').n(west=(-440, -70), east=(440, -70), wharf=(-440, 70), mill=(440, 70), north=(0, -340), south=(0, 340))
l.r('west', 'n0').r('n2', 'east').r('wharf', 's0').r('s2', 'mill').r('north', 'n1').r('south', 's1')
l.d('north', 'south', 200).d('west', 'mill', 130).d('wharf', 'east', 130).d('west', 'south', 70).d('east', 'south', 70).d('north', 'wharf', 70).d('north', 'mill', 70)
l.tight('n0', 'n1').tight('n1', 'n2').houses(9, gap=5)

l = L('island', 'An island for two', 'river', 'The island lives from its visitors, and at nine they all want to cross at the same time.', 'bridge tunnel roundabout one-way signs', target=45, most=2600000)
l.water((-700, -60), (-190, -60), (-60, -170), (200, -170), (330, 0), (200, 170), (-60, 170), (-190, 60), (-700, 60), (-700, 330), (700, 330), (700, -330), (-700, -330)) if False else None
l.water((-260, -420), (-120, -420), (-120, 420), (-260, 420)).water((240, -420), (380, -420), (380, 420), (240, 420))
l.n(north=(-560, -180), south=(-560, 180), shore=(-360, 0), quay=(-60, 0), hotel=(180, -200), beach=(180, 200), p=(60, 0), far=(560, 0), e=(440, 0))
l.path('north shore south').r('shore', 'quay', kind='bridge').r('quay', 'p').r('p', 'hotel').r('p', 'beach').r('p', 'e', kind='bridge').r('e', 'far')
l.d('north', 'hotel', 170, 90).d('south', 'beach', 170, 90).d('north', 'far', 130).d('south', 'far', 130).d('far', 'hotel', 50).d('far', 'beach', 50).houses(9)
l.scales = [1.64, 1.68]

l = L('locks', 'Two rivers', 'river', 'The town sits between two rivers. Each has one bridge, and they are at opposite ends.', '=build demolish lanes lights bridge signs roundabout', target=42, most=3000000)
l.water((-160, -500), (-90, -500), (-90, 500), (-160, 500)).water((90, -500), (160, -500), (160, 500), (90, 500))
l.n(a=(-260, -220), b=(0, -220), c=(0, 220), d=(260, 220), w1=(-520, -220), w2=(-260, 200), w3=(-520, 60), e1=(520, 220), e2=(260, -200), e3=(520, -60), m=(0, 0), w=(-260, 60), e=(260, -60))
l.r('w1', 'a').r('a', 'b', kind='bridge').path('b m c').r('c', 'd', kind='bridge').r('d', 'e1').path('a w w2').r('w', 'w3').path('d e e2').r('e', 'e3')
l.d('w1', 'e1', 130).d('w2', 'e2', 110).d('w3', 'e3', 130).d('w1', 'w2', 60).d('e1', 'e2', 60).d('w3', 'e2', 50).d('e3', 'w2', 50).houses(9)

l = L('causeway', 'The harbour dam', 'coast', 'Lorries from the harbour and bathers for the beach share one dam.', 'bridge roundabout signs one-way', target=42, most=2200000)
l.water((-600, 40), (-60, 40), (-60, 300), (-600, 300)).water((60, 40), (600, 40), (600, 300), (60, 300))
l.n(west=(-480, -60), a=(0, -60), east=(480, -60), city=(0, -360), dam=(0, 340), port=(-330, 400), beach=(330, 400), end=(-560, 400), pier=(560, 400), h=(-160, -360))
l.path('west a east').r('city', 'a').r('a', 'dam').path('dam port end').path('dam beach pier')
del l.nodes['h']
l.d('west', 'end', 110).d('west', 'pier', 70).d('east', 'end', 80).d('east', 'pier', 80).d('city', 'end', 70).d('city', 'pier', 110).d('west', 'east', 160).houses(9, box=(-450, -380, 450, 20))

l = L('oldnew', 'Bridge for sale', 'river', 'Two bridges, but the big one is a one-way street in the wrong direction every morning.', '=lanes one-way lights signs roundabout demolish', target=42, most=1200000)
l.water((-60, -500), (60, -500), (60, 500), (-60, 500))
l.n(a=(-150, -130), b=(150, -130), c=(-150, 130), d=(150, 130), nw=(-440, -130), ne=(440, -130), sw=(-440, 130), se=(440, 130), top=(-150, -360), low=(150, 360))
l.r('a', 'b', 3, one=True, kind='bridge').r('c', 'd', 1, kind='bridge').r('nw', 'a').r('b', 'ne').r('sw', 'c').r('d', 'se').r('a', 'c').r('b', 'd').r('top', 'a').r('low', 'd')
l.d('nw', 'ne', 120, 330).d('sw', 'se', 120, 260).d('nw', 'se', 40, 90).d('sw', 'ne', 40, 90).d('top', 'low', 60, 90).houses(9)

# ---- Business
def ways(l, c, r, **k):
    for n, (dx, dy) in k.items(): l.n(**{n: (l.nodes[c][0]+dx*r, l.nodes[c][1]+dy*r)}).r(n, c)
l = L('mall', 'Saturday at the mall', 'mall', 'One car park, one gate, and the sale has just begun.', O, target=42, most=1500000)
l.n(mall=(0, 260), gate=(0, 60), m=(0, -60), west=(-460, -60), east=(460, -60), p=(-200, 60), q=(200, 60), w=(-200, -60), e=(200, -60), north=(0, -340), nw=(-200, -340), park=(-200, 260))
l.path('west w m e east', 2).r('m', 'gate').r('gate', 'mall').r('north', 'm').r('nw', 'w').path('p gate q', speed=30).r('p', 'park', speed=30)
l.lights('m')
l.d('west', 'mall', 200, 160).d('east', 'mall', 200, 160).d('north', 'mall', 90, 70).d('west', 'east', 420).d('nw', 'park', 70).d('nw', 'east', 50)
l.r('q', 'e', speed=30) if False else None
l.block(40, 90, 170, 230).houses(7)

l = L('stadium', 'Final whistle', 'mall', 'The match is over. Everyone leaves at once, by the same narrow street.', O, target=42, most=1600000)
l.n(stadium=(0, 0), a=(0, -170), b=(170, 0), nw=(-400, -170), ne=(400, -170), se=(400, 170), s=(0, 340), c=(170, -170), d=(170, 170), e=(0, 170), sw=(-400, 170))
l.r('stadium', 'a').path('nw a c ne').r('c', 'd').path('sw e d se').r('e', 's')
del l.nodes['b']
l.d('stadium', 'nw', 190, 20).d('stadium', 'ne', 190, 20).d('stadium', 'se', 170, 20).d('stadium', 's', 120, 20).d('stadium', 'sw', 120, 20).d('nw', 'ne', 100).d('sw', 'se', 100)
l.block(-140, -110, -40, 110).tight('stadium', 'a', depth=30, end=22).houses(8)

l = L('shift', 'Change of shift', 'industry', 'The early shift goes home, the late shift arrives, and both want the same gate.', O, target=42, most=1500000)
l.n(works=(0, -300), gate=(0, -120), steel=(-240, -300), glass=(240, -300), w=(-240, -120), e=(240, -120), west=(-460, 100), east=(460, 100), a=(-240, 100), b=(0, 100), c=(240, 100), south=(0, 340))
l.path('works gate b south').path('steel w gate e glass').path('west a b c east', 2)
l.d('works', 'west', 130).d('works', 'east', 130).d('steel', 'east', 120).d('glass', 'west', 120).d('steel', 'south', 60).d('glass', 'south', 60).d('west', 'east', 340).houses(8)

l = L('rails', 'Behind the tracks', 'industry', 'Warehouses block every short cut. The old tunnel under the yard has been closed for years.', '=build demolish lanes tunnel lights', target=42, most=3500000)
l.n(nw=(-460, -200), ne=(460, -200), sw=(-460, 200), se=(460, 200), a=(-100, -200), b=(320, -200), c=(-100, 200), d=(320, 200), n=(-100, -400), s=(-100, 400))
l.path('nw a b ne').path('sw c d se').r('b', 'd').r('n', 'a').r('s', 'c')
for x in range(-420, 280, 100): l.block(x, -150, x+86, -20).block(x, 0, x+86, 150)
l.d('n', 's', 190).d('nw', 'sw', 120).d('nw', 'se', 80).d('sw', 'ne', 80).d('nw', 'ne', 60).d('sw', 'se', 60).houses(6)

l = L('hospital', 'Quiet, please', 'estate', 'The hospital stands in the middle of the only through road. Every car passes under its windows.', O, target=42, most=1800000)
l.n(west=(-460, 0), a=(-230, 0), clinic=(0, 0), b=(230, 0), east=(460, 0), n=(-230, -300), s=(230, 300), n2=(230, -300), s2=(-230, 300), e1=(0, -200))
del l.nodes['e1']
l.path('west a', 1).path('b east', 1).path('a clinic b', speed=30).r('n', 'a').r('s', 'b').r('n2', 'b').r('s2', 'a')
l.d('west', 'east', 230).d('n', 's', 110).d('n2', 's2', 110).d('n', 'east', 50).d('s2', 'east', 50).d('west', 's', 50)
del l.nodes['clinic']; l.nodes['clinic'] = (0, 0)
l.block(-90, 20, 90, 120).houses(8)

l = L('school', 'The school run', 'estate', 'Parents drop the children, turn around and go back the way they came.', '=lanes lights build demolish one-way', target=42, most=1300000)
l.n(school=(0, -230), a=(0, -60), b=(0, 120), west=(-440, 120), east=(440, 120), south=(0, 360), l1=(-220, -60), l2=(-220, 120), r1=(220, -60), r2=(220, 120), home=(-440, -60), park=(440, -60))
l.r('school', 'a').r('a', 'b').path('west l2 b r2 east').r('b', 'south').r('home', 'l1').r('l1', 'l2').r('park', 'r1').r('r1', 'r2')
l.d('west', 'school', 150).d('east', 'school', 150).d('south', 'school', 110).d('home', 'school', 60).d('park', 'school', 60).d('west', 'east', 110).houses(9)

# ---- Fast roads
def motorway(l, names, xs, y, lanes=2, gap=9, speed=90):
    """Two one-way carriageways with nodes nameE/nameW at every x."""
    for n, x in zip(names, xs): l.n(**{n+'e': (x, y+gap), n+'w': (x, y-gap)})
    for a, b in zip(names, names[1:]):
        l.r(a+'e', b+'e', lanes, speed, one=True); l.r(b+'w', a+'w', lanes, speed, one=True)
    return l
l = L('slip', 'Exit 12', 'motorway', 'The motorway flows, but the road at the end of the exit does not, and the queue grows back.', O, target=42, most=1500000)
motorway(l, ['w', 'a', 'b', 'e'], [-560, -260, 260, 560], 0, gap=14)
l.n(n1=(0, -130), s1=(0, 130), north=(0, -400), south=(0, 400), nw=(-300, -130), se=(300, 130))
l.r('n1', 's1', kind='bridge', speed=60).r('north', 'n1').r('south', 's1').r('nw', 'n1').r('se', 's1')
l.r('ae', 's1', 1, 60, via=((-150, 90),), one=True).r('s1', 'be', 1, 60, via=((150, 60),), one=True).r('bw', 'n1', 1, 60, via=((150, -90),), one=True).r('n1', 'aw', 1, 60, via=((-150, -60),), one=True)
l.d('we', 'ee', 700, 0).d('ew', 'ww', 700, 0).d('we', 'north', 190, 0).d('we', 'south', 80, 0).d('ew', 'south', 190, 0).d('ew', 'north', 80, 0).d('north', 'ww', 120, 0).d('south', 'ee', 120, 0).d('north', 'ee', 120, 0).d('south', 'ww', 120, 0).d('north', 'south', 100).d('nw', 'se', 40).houses(8)

l = L('lanedrop', 'Two into one', 'motorway', 'Two lanes become one, just before two villages want to get on.', 'one-way roundabout signs bridge', target=40, most=2200000)
l.n(west=(-560, 0), a=(-300, 0), b=(-60, 0), c=(180, 0), east=(560, 0), n=(-60, -300), s=(180, 300))
l.r('west', 'a', 2, 80).path('a b c', 1, 60).r('c', 'east', 2, 80).r('n', 'b').r('s', 'c')
l.d('west', 'east', 620, 520).d('n', 'west', 80).d('n', 'east', 80).d('s', 'west', 80).d('s', 'east', 80).houses(8)

l = L('beltway', 'The broken ring', 'motorway', 'Somebody planned a ring road and ran out of money at two thirds.', O, target=42, most=2200000)
import math
P = [(round(300*math.cos(math.radians(t))), round(300*math.sin(math.radians(t)))) for t in range(-150, 210, 60)]
for i, p in enumerate(P): l.n(**{'r%d' % i: p, 'g%d' % i: (round(p[0]*1.75), round(p[1]*1.75))}).r('g%d' % i, 'r%d' % i)
l.n(c=(0, 0)).path('r0 r1 r2 r3 r4', 1, 70)
for i in (0, 2, 4, 5): l.r('r%d' % i, 'c')
l.lights('c')
l.d('g5', 'g0', 130).d('g5', 'g4', 130).d('g5', 'g2', 90).d('g0', 'g3', 80).d('g1', 'g4', 80).d('g4', 'g0', 80).d('g3', 'g5', 80).houses(9)

l = L('airport', 'Final call', 'airport', 'Runways on both sides, one road in the middle, and the plane leaves in twenty minutes.', '=lanes lights tunnel build demolish one-way', target=42, most=3500000)
l.n(terminal=(0, -250), a=(0, -60), cargo=(-260, -60), hotel=(260, -60), city=(0, 380), m=(0, 200), west=(-480, 200), east=(480, 200))
l.path('terminal a m city').path('cargo a hotel').path('west m east')
l.block(-420, 0, -30, 130).block(30, 0, 420, 130)
l.d('city', 'terminal', 210).d('west', 'terminal', 140).d('east', 'terminal', 140).d('city', 'cargo', 60).d('east', 'hotel', 60).d('west', 'cargo', 60).d('west', 'east', 160).houses(6)

l = L('pass', 'The mountain pass', 'snow', 'The road crawls up, over and down again. A tunnel would be shorter, but it is not cheap.', '=build demolish lanes tunnel bridge', target=40, most=4500000)
l.n(valley=(-440, 120), a=(-200, 120), b=(200, 120), plain=(440, 120), hut=(0, -260), lake=(-200, 360), ski=(200, 360))
l.r('valley', 'a').r('b', 'plain').r('a', 'hut', 1, 30, via=((-190, -60), (-110, -200))).r('hut', 'b', 1, 30, via=((110, -200), (190, -60))).r('lake', 'a').r('ski', 'b')
for x, y in ((-160, -40), (-75, -120), (10, -120), (95, -40), (-160, 40), (-75, -40), (10, -40), (95, 40), (-75, 40), (10, 40), (-120, 120), (-35, 120), (50, 120)): l.block(x, y, x+66, y+62)
l.ideas = ['build two-way 1 tunnel -200 120 200 120\n', 'build two-way 1 tunnel -200 120 200 120\nlanes -300 120 two-way 2\nlanes 300 120 two-way 2\n', 'build two-way 2 tunnel -200 120 200 120\n']
l.d('valley', 'plain', 420).d('lake', 'plain', 170).d('ski', 'valley', 170).d('lake', 'ski', 60).houses(4)
l.start = 70; l.scales = [1.0, 1.1, 1.2, 1.3]; l.patience = 2

l = L('ribbon', 'Ribbon town', 'desert', 'One endless road, ten little side roads, and everybody turns off somewhere.', O, target=48, most=3000000); l.big = True; l.patience = 2; l.start = 78; l.scales = [1.3, 1.36, 1.41]; l.ideas = ['build two-way 1 -400 100 -80 100 240 100\n', 'build two-way 1 -400 100 -80 100 240 100\nbuild two-way 1 -240 -100 80 -100 400 -100\n']
l.n(west=(-560, 0), east=(560, 0)); N = []
for i, x in enumerate(range(-400, 401, 160)):
    l.n(**{'m%d' % i: (x, 0), 'x%d' % i: (x, -230 if i % 2 else 230)}).r('m%d' % i, 'x%d' % i); N.append('m%d' % i)
l.path('west '+' '.join(N)+' east')
l.d('west', 'east', 270).d('x0', 'x3', 70).d('x1', 'x4', 70).d('x2', 'x5', 70).d('x0', 'east', 50).d('x5', 'west', 50).d('x1', 'x5', 50).d('x2', 'west', 40)
for a, b in (('m1', 'm2'), ('m2', 'm3'), ('m3', 'm4')): l.tight(a, b, depth=40, end=20)
l.houses(9)
