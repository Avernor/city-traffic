import math
from kit import Level
from country_and_old import L
from water_and_business import motorway
O = 'one-way roundabout signs'
def ring(l, p, n, r, turn=0, cx=0, cy=0, flat=1.0):
    for i in range(n):
        t = math.radians(turn+360*i/n); l.nodes[f'{p}{i}'] = (round(cx+r*math.cos(t)), round(cy+r*flat*math.sin(t)))
    return l

# ---- Seasons
l = L('shortcut', 'The clever short cut', 'autumn', 'A lane behind the vineyard brings everybody to the same two narrow ends. The farmer wants it closed, but then where would they all go?', '=demolish lanes lights signs', target=40, most=700000); l.scales = [0.83]; l.start = 66; l.patience = 2
l.n(west=(-480, 0), a=(-280, 0), up=(0, -200), low=(0, 200), b=(280, 0), east=(480, 0), farm=(0, -400), cellar=(0, 400))
l.r('west', 'a').r('a', 'up', 1, 40).r('up', 'b', 1, 70, via=((200, -170),)).r('a', 'low', 1, 70, via=((-200, 170),)).r('low', 'b', 1, 40).r('up', 'low', 1, 60).r('b', 'east').r('farm', 'up').r('cellar', 'low')
l.d('west', 'east', 1200, 500).d('farm', 'east', 200, 120).d('cellar', 'west', 200, 120).houses(8)

l = L('harvest', 'Harvest home', 'autumn', 'Tractors, trailers and the wine festival. Three farms share one lane to the barns.', 'one-way signs', target=38, most=1300000)
l.n(barns=(420, 0), c=(200, 0), b=(0, 0), a=(-200, 0), hill=(-430, 0), f1=(-200, -290), f2=(0, 290), f3=(200, -290), road=(200, 300))
l.path('hill a b c barns', 1, 40).r('f1', 'a').r('f2', 'b').r('f3', 'c').r('road', 'c')
l.d('hill', 'barns', 160).d('f1', 'barns', 130).d('f2', 'barns', 130).d('f3', 'road', 110).d('hill', 'road', 60).d('f1', 'f2', 40).houses(8)

l = L('leaves', 'Wet leaves', 'autumn', 'Two winding roads cross in the forest. The trees may stay, but the crossing must go.', '=build demolish bridge lanes', target=35, most=1500000)
l.n(nw=(-400, -260), se=(400, 260), sw=(-400, 260), ne=(400, -260), c=(0, 0))
l.r('nw', 'c', 1, 70, via=((-240, -200), (-100, -40))).r('c', 'se', 1, 70, via=((100, 40), (240, 200))).r('sw', 'c', 1, 70, via=((-240, 60), (-100, 60))).r('c', 'ne', 1, 70, via=((100, -60), (240, -60)))
l.patience = 2; l.ideas = ['build two-way 1 bridge -240 -200 -60 -150 100 -20 240 200\n', 'build two-way 1 bridge -240 60 -80 -30 240 -60\n', 'build two-way 1 bridge -300 -230 0 -120 240 -60\n', 'junction 0 0 roundabout\n']; l.scales = [1.0, 1.1, 1.2, 1.3]; l.start = 74
l.d('nw', 'se', 340).d('sw', 'ne', 340).d('nw', 'ne', 50).d('sw', 'se', 50).houses(9)

l = L('skilift', 'First snow', 'snow', 'The whole town wants to go up to the lifts, and there is one place to turn off.', O, target=42, most=1500000)
l.n(lifts=(0, -320), p=(0, -150), t=(0, 0), west=(-460, 0), east=(460, 0), w=(-230, 0), e=(230, 0), inn=(-230, 260), farm=(230, 260), hut=(-250, -150), spa=(250, -150))
l.path('west w t e east').path('lifts p t').path('hut p spa', speed=30).r('inn', 'w').r('farm', 'e')
l.d('west', 'lifts', 170, 60).d('east', 'lifts', 170, 60).d('inn', 'lifts', 70, 30).d('farm', 'lifts', 70, 30).d('west', 'east', 150).d('hut', 'east', 40).d('spa', 'west', 40).tight('p', 't', depth=40, end=22).houses(8)

l = L('frozen', 'The frozen lake', 'snow', 'The road around the lake is the only one. In winter nobody dares to cross the ice.', '=build demolish lanes lights bridge', target=40, most=3500000)
ring(l, 'k', 6, 250, 0, flat=0.75); ring(l, 'g', 6, 450, 0, flat=0.8)
ring(l, 'z', 12, 175, 0, flat=0.7); l.water(*[l.nodes.pop('z%d' % i) for i in range(12)])
for i in range(6): l.r('k%d' % i, 'k%d' % ((i+1) % 6), 1, 40).r('g%d' % i, 'k%d' % i)
l.scales = [1.6, 1.8, 2.0, 2.2]; l.patience = 2; l.d('g0', 'g3', 160).d('g1', 'g4', 140).d('g2', 'g5', 140).d('g0', 'g2', 60).d('g3', 'g5', 60).houses(7)

l = L('oasis', 'The oasis', 'desert', 'Five desert tracks end at one well, and each driver goes once around the palm trees.', O, target=42, most=1500000)
ring(l, 'p', 5, 85, -90); ring(l, 'g', 5, 400, -90)
for i in range(5): l.r('p%d' % i, 'p%d' % ((i+1) % 5), 1, 30).r('g%d' % i, 'p%d' % i)
l.d('g0', 'g2', 120).d('g1', 'g3', 120).d('g2', 'g4', 120).d('g3', 'g0', 120).d('g4', 'g1', 120).d('g0', 'g1', 50).d('g2', 'g3', 50).houses(7)

l = L('border', 'The border', 'desert', 'Four lanes arrive at a border post with one. Everybody waits, and the side roads wait longest.', '=build demolish lanes one-way', target=40, most=2500000)
l.n(west=(-520, 0), a=(-160, 0), post=(0, 0), b=(160, 0), east=(520, 0), n=(-160, -300), s=(160, 300), cafe=(-160, 300), shop=(160, -300))
l.r('west', 'a', 2, 80).r('a', 'post', 1, 20).r('post', 'b', 1, 20).r('b', 'east', 2, 80).r('n', 'a').r('cafe', 'a').r('shop', 'b').r('s', 'b')
l.block(-60, 5, 60, 60).block(-60, -60, 60, -5)
l.patience = 2; l.ideas = ['build two-way 1 -300 0 -200 100 0 130 200 100 300 0\n', 'build two-way 2 -300 0 -200 100 0 130 200 100 300 0\n', 'build one-way 2 -300 0 -200 100 0 130 200 100 300 0\nlanes -30 0 one-way 2 west\n']
l.d('west', 'east', 420, 380).d('n', 's', 70).d('cafe', 'shop', 70).houses(8)

# ---- Harbour and night
l = L('nightshift', 'Night at the docks', 'night', 'The container cranes never sleep. Neither do the drivers in the queue below them.', O+' bridge', target=42, most=2200000)
l.water((-600, 160), (600, 160), (600, 420), (-600, 420))
l.n(west=(-500, 0), a=(-300, 0), b=(-100, 0), c=(100, 0), d=(300, 0), east=(500, 0), q1=(-300, 120), q2=(-100, 120), q3=(100, 120), q4=(300, 120), n1=(-100, -300), n2=(100, -300), docks=(-480, 120), wharf=(480, 120))
l.path('west a b c d east').path('docks q1 q2 q3 q4 wharf', speed=30).r('a', 'q1').r('d', 'q4').r('n1', 'b').r('n2', 'c').lights('b', 'c')
l.d('docks', 'n2', 130).d('wharf', 'n1', 130).d('west', 'east', 190).d('docks', 'wharf', 70).d('west', 'n1', 60).d('east', 'n2', 60).d('n1', 'east', 50).d('n2', 'west', 50).houses(9)
l.scales = [1.25, 1.3]; l.start = 76; l.patience = 2

l = L('neon', 'Neon street', 'night', 'Bars on both sides, taxis in both directions, and no room for another street.', '=one-way signs lights lanes demolish', target=39, most=1000000); l.patience = 3; l.start = 80; l.scales = [1.45, 1.47, 1.48, 1.495]; l.ideas = [''.join('lanes %d %d one-way 2 %s\n' % (x, y, w) for x in (-120, 120) for y, w in ((-70, a), (70, b)))+e for a, b in (('west', 'east'), ('east', 'west')) for e in ('', 'junction 0 -70 no-left\n')]
l.grid('n', (-240, 0, 240), (-70, 70), speed=30).n(west=(-460, -70), east=(460, -70), port=(-460, 70), opera=(460, 70), club=(0, -330), casino=(0, 330))
l.r('west', 'n00').r('n20', 'east').r('port', 'n01').r('n21', 'opera').r('club', 'n10').r('casino', 'n11')
l.d('west', 'east', 230).d('port', 'opera', 230).d('club', 'casino', 90).d('west', 'opera', 50).d('port', 'east', 50).d('club', 'port', 50).d('casino', 'east', 50)
for a, b in (('n00', 'n10'), ('n10', 'n20'), ('n01', 'n11'), ('n11', 'n21')): l.tight(a, b, depth=40)
l.houses(5, gap=4)

l = L('promenade', 'The promenade', 'coast', 'Sea on one side, hotels on the other, and a single road between them for everyone.', 'one-way signs roundabout tunnel', target=42, most=2800000)
l.water((-650, 60), (650, 60), (650, 420), (-650, 420))
l.n(west=(-560, 0), east=(560, 0)); xs = (-330, -110, 110, 330)
for i, x in enumerate(xs): l.n(**{'p%d' % i: (x, 0), 'h%d' % i: (x, -170)}).r('p%d' % i, 'h%d' % i, 1, 30)
l.path('west p0 p1 p2 p3 east').path('h0 h1', speed=30).path('h2 h3', speed=30).n(hill=(-110, -400), station=(110, -400)).r('hill', 'h1').r('station', 'h2')
l.d('west', 'east', 320).d('hill', 'station', 140).d('hill', 'east', 80).d('station', 'west', 80).d('west', 'hill', 40).houses(8)

l = L('container', 'Two gates, one queue', 'industry', 'The lorries go in through one gate and out through the other, and meet themselves halfway.', '=lanes one-way lights demolish build', target=42, most=1500000)
l.n(w=(-250, -80), e=(250, -80), sw=(-250, 80), se=(250, 80), m=(0, -80), s=(0, 80), gate=(-250, -340), depot=(250, 340), west=(-500, -80), east=(500, -80), yard=(-500, 80), port=(500, 80))
l.path('w m e se s sw w', speed=40).r('m', 's', speed=40).r('gate', 'w').r('depot', 'se').r('west', 'w').r('east', 'e').r('yard', 'sw').r('port', 'se')
l.d('west', 'port', 170).d('yard', 'east', 170).d('gate', 'depot', 170).d('gate', 'yard', 50).d('east', 'depot', 50).tight('w', 'm').tight('m', 'e').tight('sw', 's').tight('s', 'se').houses(5, gap=5)
l.scales = [1.4, 1.5, 1.56, 1.65]

# ---- Fast roads
l = L('clover', 'Half a clover leaf', 'motorway', 'Two fast roads cross on two levels, and a single ramp joins them. Whoever wants to turn has to take it.', O+' bridge', target=42, most=3000000)
l.n(west=(-620, 0), east=(620, 0), north=(0, -480), south=(0, 480), w=(-190, 0), e=(190, 0), n=(0, -190), s=(0, 190))
l.r('west', 'w', 2, 70).r('w', 'e', 2, 70, kind='bridge').r('e', 'east', 2, 70).r('north', 'n', 2, 70).r('n', 's', 2, 70).r('s', 'south', 2, 70).r('e', 'n', 1, 40, via=((170, -90), (90, -170)))
l.d('west', 'east', 380).d('north', 'south', 380).d('west', 'south', 110).d('east', 'north', 130).d('north', 'west', 110).d('south', 'east', 110).houses(8, gap=40)

l = L('weave', 'Left or right?', 'motorway', 'Two fast roads join and part again after two hundred metres. Everybody has to change sides.', '=build demolish lanes lights one-way roundabout bridge', target=39, most=3000000)
l.n(nw=(-520, -200), sw=(-520, 200), a=(-130, 0), b=(130, 0), ne=(520, -200), se=(520, 200))
l.r('nw', 'a', 2, 70).r('sw', 'a', 2, 70).r('a', 'b', 2, 70).r('b', 'ne', 2, 70).r('b', 'se', 2, 70)
l.d('nw', 'se', 360).d('sw', 'ne', 360).d('nw', 'ne', 160).d('sw', 'se', 160).houses(9, gap=22)
l.scales = [1.15, 1.2, 1.25]; l.patience = 2
l.ideas = ['build two-way 1 -325 -125 325 -125\nbuild two-way 1 -325 125 325 125\n', 'build two-way 1 -325 -125 325 -125\n']
l.idea('weave')

l = L('toofar', 'The next exit is far', 'motorway', 'The motorway cuts the town in two. There is one bridge over it, and it is narrow.', O+' bridge tunnel', target=42, most=3500000)
motorway(l, ['w', 'e'], [-620, 620], 0, gap=9)
l.n(nw=(-480, -160), n1=(-180, -160), n2=(200, -160), ne=(480, -160), s1=(-180, 160), s2=(200, 160), sw=(-480, 160), se=(480, 160), top=(-180, -400), low=(200, 400))
l.path('nw n1 n2 ne').path('sw s1 s2 se').r('n2', 's2', 1, 40, kind='bridge').r('top', 'n1').r('low', 's2')
l.d('we', 'ee', 800, 0).d('ew', 'ww', 800, 0).d('nw', 'sw', 130).d('top', 'low', 130).d('ne', 'se', 110).d('nw', 'se', 70).d('sw', 'ne', 70).houses(9)
l.scales = [1.7, 1.75, 1.85]

l = L('dumbbell', 'Under the flyover', 'motorway', 'Two crossings under one flyover, and the short street between them carries everybody.', O, target=42, most=1600000); l.start = 78; l.scales = [1.4, 1.47, 1.55]
l.n(north=(0, -400), a=(0, -65), b=(0, 65), south=(0, 400), nw=(-420, -150), ne=(420, -150), sw=(-420, 150), se=(420, 150), w=(-560, 0), e=(560, 0))
l.path('north a b south').r('w', 'e', 2, 90, kind='bridge').r('nw', 'a').r('ne', 'a').r('sw', 'b').r('se', 'b')
l.d('w', 'e', 600).d('north', 'south', 170).d('nw', 'se', 90).d('ne', 'sw', 90).d('nw', 'south', 60).d('sw', 'north', 60).d('ne', 'south', 50).d('se', 'north', 50).houses(9)

# ---- Big city
def city(l, xs, ys, reach=230, **k):
    l.grid('n', xs, ys, **k); n, m = len(xs), len(ys)
    for i, x in enumerate(xs): l.n(**{'t%d' % i: (x, ys[0]-reach), 'u%d' % i: (x, ys[-1]+reach)}).r('t%d' % i, 'n%d0' % i).r('u%d' % i, 'n%d%d' % (i, m-1))
    for j, y in enumerate(ys): l.n(**{'w%d' % j: (xs[0]-reach, y), 'e%d' % j: (xs[-1]+reach, y)}).r('w%d' % j, 'n0%d' % j).r('e%d' % j, 'n%d%d' % (n-1, j))
    return l
l = L('downtown', 'Downtown', 'centre', 'Sixteen crossings, and all sixteen are full. In other big cities every second street goes one way, the next one the other way, and the outer ones go round anticlockwise.', O, target=50, delay=140, most=4000000)
city(l, (-300, -100, 100, 300), (-300, -100, 100, 300), speed=50)
l.lights('n11', 'n21', 'n12', 'n22'); l.patience = 4; l.big = True; l.start = 80; l.scales = [1.7, 1.8, 1.9]
for a, b, v in (('w1', 'e1', 180), ('w2', 'e2', 180), ('t1', 'u1', 160), ('t2', 'u2', 160), ('w0', 'u3', 60), ('t0', 'e3', 60), ('t3', 'w3', 60), ('e0', 'u0', 60), ('t2', 'e2', 60)): l.d(a, b, v)
for a, b in (('n01', 'n11'), ('n11', 'n21'), ('n21', 'n31'), ('n21', 'n22'), ('n22', 'n23')): l.tight(a, b, depth=40, end=26)
l.houses(20, gap=14, size=(60, 90))
l.idea('downtown')

l = L('boulevard', 'The grand boulevard', 'centre', 'Four lanes, five traffic lights, and red at every single one.', O, target=44, most=2200000)
l.n(west=(-620, 0), east=(620, 0)); N = []
for i, x in enumerate((-400, -200, 0, 200, 400)): l.n(**{'b%d' % i: (x, 0), 't%d' % i: (x, -270), 'u%d' % i: (x, 270)}).r('t%d' % i, 'b%d' % i).r('b%d' % i, 'u%d' % i).lights('b%d' % i); N.append('b%d' % i)
l.patience = 4; l.start = 74; l.scales = [1.12, 1.2]; l.ideas = [''.join('junction %d 0 %s\n' % (x, c) for x, c in zip((-400, -200, 0, 200, 400), k)) for k in (['give-way']*5, ['give-way', 'lights longer 1 0', 'give-way', 'lights longer 1 0', 'give-way'], ['give-way', 'roundabout', 'give-way', 'roundabout', 'give-way'], ['give-way', 'lights', 'give-way', 'roundabout', 'give-way'])]
l.path('west '+' '.join(N)+' east', 2)
l.d('west', 'east', 620, 620)
for i, v in enumerate((130, 230, 140, 250, 150)): l.d('t%d' % i, 'u%d' % i, v)
l.d('t0', 'east', 50).d('u4', 'west', 50).d('t2', 'west', 50).d('u2', 'east', 50).houses(12)

l = L('citadel', 'Inside the walls', 'oldtown', 'Four gates in a wall that has stood for eight hundred years. All roads lead through the middle.', '=build demolish lanes one-way lights signs roundabout', target=42, most=2200000)
ring(l, 'i', 4, 150, -90); ring(l, 'o', 4, 290, -90); ring(l, 'g', 4, 480, -90, flat=0.95)
l.n(c=(0, 0)).lights('c')
for i in range(4): l.r('i%d' % i, 'c', 1, 30).r('o%d' % i, 'i%d' % i, 1, 30).r('g%d' % i, 'o%d' % i)
l.path('o0 o1').path('o2 o3').path('i1 i2', speed=30).path('i3 i0', speed=30)
for sx in (-1, 1):
    for sy in (-1, 1): l.block(*sorted((sx*40, sx*130))[:1], *sorted((sy*40, sy*62))[:1], sorted((sx*40, sx*130))[1], sorted((sy*40, sy*62))[1])
l.scales = [1.95, 2.1, 2.25]; l.patience = 2; l.start = 80; l.target = 45
l.d('g0', 'g2', 200).d('g1', 'g3', 200).d('g0', 'g1', 70).d('g2', 'g3', 70).d('g0', 'g3', 70).d('g1', 'g2', 70).houses(8)

l = L('riverside', 'Both banks', 'centre', 'A city on two banks: three bridges, one of them closed, and offices everywhere.', O+' bridge tunnel', target=45, most=4500000)
l.water((-800, -40), (800, -40), (800, 40), (-800, 40))
xs = (-360, -120, 120, 360)
for i, x in enumerate(xs): l.n(**{'a%d' % i: (x, -110), 'b%d' % i: (x, 110), 't%d' % i: (x, -300), 'u%d' % i: (x, 300), 'g%d' % i: (x, -500), 'h%d' % i: (x, 500)}).path('g%d t%d a%d' % (i, i, i)).path('b%d u%d h%d' % (i, i, i))
l.path('a0 a1 a2 a3').path('b0 b1 b2 b3').path('t0 t1 t2 t3').path('u0 u1 u2 u3').r('a0', 'b0', kind='bridge').r('a2', 'b2', 2, kind='bridge').lights('a2', 'b2'); l.patience = 4; l.big = True; l.start = 74; l.scales = [1.5, 1.6, 1.7]; l.ideas = ['build two-way 2 bridge -120 -110 -120 110\n', 'build two-way 2 bridge -120 -110 -120 110\nbuild two-way 2 bridge 360 -110 360 110\n']
l.n(w1=(-600, -110), w2=(-600, 110), e1=(600, -110), e2=(600, 110)).r('w1', 'a0').r('w2', 'b0').r('e1', 'a3').r('e2', 'b3')
for i in range(4): l.d('g%d' % i, 'h%d' % (3-i), 110)
l.d('w1', 'e2', 90).d('w2', 'e1', 90).d('g1', 'h1', 80).d('g3', 'h3', 80).houses(18)

l = L('capital', 'The capital', 'centre', 'Two rings, eight avenues, one government quarter, and every minister is late.', '=build demolish lanes lights one-way roundabout bridge tunnel', target=45, delay=110, most=6000000)
ring(l, 'i', 8, 170, 0); ring(l, 'o', 8, 400, 0); ring(l, 'g', 8, 620, 0)
for i in range(8):
    l.r('i%d' % i, 'i%d' % ((i+1) % 8), 1, 40).r('g%d' % i, 'o%d' % i, 1, 60)
    if i != 5: l.r('o%d' % i, 'o%d' % ((i+1) % 8), 1, 60)
    if i % 2 == 0: l.r('o%d' % i, 'i%d' % i, 1, 50)
l.patience = 5; l.big = True; l.start = 74; l.scales = [0.9, 1.0, 1.1]; l.ideas = ['build two-way 2 %d %d %d %d\n' % (*l.nodes['o5'], *l.nodes['o6'])]
for i in range(4): l.d('g%d' % i, 'g%d' % (i+4), 150)
for i in range(8): l.d('g%d' % i, 'g%d' % ((i+3) % 8), 45, 45)
for k in (0, 2, 4, 6): l.tight('o%d' % k, 'i%d' % k, depth=40, end=50)
l.block(-90, -90, 90, 90).houses(16)
l.idea('capital')

l = L('games', 'Opening ceremony', 'centre', 'Tonight the whole world is watching, and the whole world is stuck in front of the arena.', O+' bridge tunnel', target=45, most=6000000)
city(l, (-360, -120, 120, 360), (-200, 0, 200), speed=50, skip='n10-n20 n11-n21')
l.patience = 4; l.big = True; l.start = 75; l.scales = [1.4, 1.5, 1.6]; l.n(arena=(0, 90), plaza=(0, 0)).r('arena', 'plaza', 2, 30).r('plaza', 'n11', 1, 30).r('plaza', 'n21', 1, 30).block(-80, 40, -16, 150).block(16, 40, 80, 150).lights('n11', 'n21')
for g, v in (('w1', 130), ('e1', 130), ('t0', 80), ('t3', 80), ('u0', 80), ('u3', 80), ('t1', 60), ('u2', 60)): l.d(g, 'arena', v, 30)
l.d('w0', 'e0', 120).d('w2', 'e2', 130).d('t1', 'u1', 90).d('t2', 'u2', 90).d('w0', 'u3', 50).d('w2', 't3', 50)
for a, b in (('n00', 'n10'), ('n20', 'n30'), ('n12', 'n22')): l.tight(a, b, depth=40, end=26)
l.houses(16)
l.idea('games')
