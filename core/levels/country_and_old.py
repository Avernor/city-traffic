from kit import Level
def L(*a, start=84, most=2500000, scales=None, free=False, **k):
    l = Level(*a, **k); l.start, l.most, l.free = start, most, free
    if scales: l.scales = scales
    return l

# ---- Country roads: build, demolish, lanes, lights
l = L('sideroad', 'Nobody lets me out', 'village', 'The main road is never empty, so drivers from the farms wait for ever.', target=35, most=900000, start=75)
l.n(town=(-380, 0), coast=(380, 0), farms=(-60, 330), c=(-60, 0)).path('town c coast').r('farms', 'c')
l.d('town', 'coast', 520, 520).d('farms', 'coast', 170, 60).d('farms', 'town', 120, 60).houses(7)

l = L('redlights', 'Red, red, red', 'village', 'Someone sold this village three sets of traffic lights. Hardly anyone uses the side roads.', target=30, most=400000, start=62, free=True)
l.n(west=(-420, 0), east=(420, 0), a=(-200, 0), b=(0, 0), c=(200, 0), mill=(-200, -260), pond=(0, 260), barn=(200, -260)).lights('a', 'b', 'c')
l.path('west a b c east').r('mill', 'a').r('pond', 'b').r('barn', 'c')
l.d('west', 'east', 430, 430).d('mill', 'pond', 25).d('barn', 'west', 25).d('pond', 'east', 25).houses(9)

l = L('stagger', 'Two corners', 'village', 'Two side roads miss each other by a few metres, and the cars in between block both.', target=40, most=1200000)
l.n(west=(-380, 0), east=(380, 0), a=(-45, 0), b=(45, 0), quarry=(-45, -320), lake=(45, 320)).path('west a b east').r('quarry', 'a').r('lake', 'b')
l.d('quarry', 'lake', 330, 330).d('west', 'east', 260, 260).d('quarry', 'east', 60, 40).d('lake', 'west', 60, 40).houses(7)

l = L('funnel', 'The narrow bit', 'junction', 'A wide road squeezes through a gap between old houses, right where the station street joins.', target=40, most=1500000)
l.n(west=(-420, 0), east=(420, 0), a=(-170, 0), m=(0, 0), b=(170, 0), station=(0, -300)).lights('m')
l.r('west', 'a', 2).r('a', 'm').r('m', 'b').r('b', 'east', 2).r('station', 'm')
l.d('west', 'east', 560, 560).d('station', 'west', 110).d('station', 'east', 110).tight('a', 'm').houses(8)

l = L('ladder', 'The missing rung', 'village', 'Two long roads run side by side. Only one street joins them, and it is at the far end.', target=40, most=1500000)
l.n(oak=(-400, -140), elm=(-400, 140), a=(230, -140), b=(230, 140), north=(400, -140), south=(400, 140), p=(-120, -140), q=(-120, 140), chapel=(-120, -330), dairy=(-120, 330))
l.path('oak p a north').path('elm q b south').r('a', 'b').r('chapel', 'p').r('dairy', 'q')
l.d('oak', 'south', 170, 150).d('elm', 'north', 170, 150).d('chapel', 'dairy', 150, 150).d('oak', 'north', 90).d('elm', 'south', 90).houses(9)

l = L('hamlet', 'Six roads, one tree', 'village', 'Everything meets at the old oak. It was fine with horses.', target=42, most=1500000)
l.n(oak=(0, 0), a=(-360, -120), b=(-360, 130), c=(0, 320), d=(360, 120), e=(360, -130), f=(0, -320)).lights('oak')
for x in 'abcdef': l.r(x, 'oak')
for x, y, v in (('a', 'd', 130), ('b', 'e', 130), ('c', 'f', 110), ('a', 'c', 70), ('e', 'c', 70), ('f', 'd', 70), ('b', 'f', 70)): l.d(x, y, v)
l.houses(8, gap=20)
l.nodes = {{'a':'windmill','b':'orchard','c':'brook','d':'smithy','e':'inn','f':'church'}.get(k, k): v for k, v in l.nodes.items()}
m = {'a':'windmill','b':'orchard','c':'brook','d':'smithy','e':'inn','f':'church'}
l.roads = [(m.get(a, a), m.get(b, b), *r) for a, b, *r in l.roads]; l.demand = [(m.get(a, a), m.get(b, b), v) for a, b, v in l.demand]

# ---- Old streets
O = 'one-way roundabout signs'
l = L('wrongway', 'Wrong way round', 'oldtown', 'Both one-way streets lead east. Whoever wants to go west has to take the back lane.', '=demolish lanes lights one-way signs', target=38, most=900000); l.start = 70; l.scales = [1.35, 1.45, 1.55]; l.patience = 2
l.n(west=(-440, 0), east=(440, 0), a=(-240, 0), b=(240, 0), n1=(-120, -110), n2=(120, -110), s1=(-120, 110), s2=(120, 110), abbey=(120, -330), docks=(-120, 330))
l.r('west', 'a', 2).r('b', 'east', 2).r('a', 'n1', 2, one=True).r('n1', 'n2', 2, one=True).r('n2', 'b', 2, one=True).r('a', 'b', 1, 30)
l.r('a', 's1', 2, one=True).r('s1', 's2', 2, one=True).r('s2', 'b', 2, one=True).r('abbey', 'n2').r('docks', 's1')
l.d('west', 'east', 380, 980).d('abbey', 'east', 50, 60).d('docks', 'east', 50, 60)
l.tight('n1', 'n2').tight('s1', 's2').tight('a', 'b', depth=30, end=60).houses(8, gap=3)

l = L('noleft', 'Everyone turns left', 'junction', 'One driver waits to turn left, and twenty wait behind.', '=demolish lanes lights one-way signs roundabout build', target=42, most=900000)
l.n(west=(-400, 0), east=(400, 0), north=(0, -330), south=(0, 330), c=(0, 0), ne=(170, -170), t1=(170, 0), t2=(0, -170)).lights('c')
l.path('west c t1 east').path('north t2 c south').r('t2', 'ne', speed=40).r('ne', 't1', speed=40)
l.d('west', 'north', 190, 60).d('east', 'south', 190, 60).d('west', 'east', 230, 230).d('north', 'south', 170, 170).tight('west', 'c', end=70).tight('c', 'south', end=20).houses(7)

l = L('greenwave', 'Green for whom?', 'junction', 'The lights give everybody the same time. The harbour street has four times as many cars.', '=lanes lights signs demolish', target=45, most=500000)
l.n(harbour=(-420, 0), city=(420, 0), a=(-120, 0), b=(120, 0), school=(-120, -300), park=(-120, 300), hill=(120, -300), mill=(120, 300)).lights('a', 'b')
l.path('harbour a b city').path('school a park').path('hill b mill')
l.d('harbour', 'city', 520, 480).d('school', 'park', 90).d('hill', 'mill', 90).d('school', 'city', 30).d('mill', 'harbour', 30)
l.tight('harbour', 'a', end=30).tight('a', 'b').tight('b', 'city', end=30).houses(6, gap=5)

l = L('priority', 'Who goes first?', 'oldtown', 'A wide, sleepy road has right of way over the street that everybody uses.', '=lanes lights signs one-way', target=35, most=300000)
l.n(palace=(0, -330), garden=(0, 330), c=(0, 0), d=(-190, 0), market=(-400, 0), bridge=(400, 0), e=(190, 0), tower=(-190, 300), gate=(190, -300))
l.r('palace', 'c', 2).r('c', 'garden', 2).path('market d c e bridge').r('tower', 'd', 2).r('gate', 'e', 2)
l.d('market', 'bridge', 560, 560).d('palace', 'garden', 330).d('tower', 'market', 40).d('gate', 'bridge', 40).d('tower', 'gate', 20)
l.tight('market', 'd', end=30).tight('d', 'c', end=22).tight('c', 'e', end=22).tight('e', 'bridge', end=30).houses(5, gap=5)

l = L('square', 'Cathedral square', 'oldtown', 'Four streets, four corners, and a cathedral that nobody will move.', O+' ', target=42, most=1200000)
l.n(a=(-90, -90), b=(90, -90), c=(90, 90), d=(-90, 90), north=(-90, -360), east=(400, -90), south=(90, 360), west=(-400, 90))
l.path('a b c d a', speed=40).r('north', 'a').r('east', 'b').r('south', 'c').r('west', 'd')
l.d('north', 'south', 220).d('east', 'west', 220).d('north', 'west', 80).d('south', 'east', 80).d('north', 'east', 80).d('south', 'west', 80)
l.block(-80, -80, 80, 80).tight('a', 'north', end=30).tight('b', 'east', end=30).tight('c', 'south', end=30).tight('d', 'west', end=30).houses(4, gap=5)

l = L('alleys', 'The alleys', 'oldtown', 'A web of alleys without a single sign. You can build nothing here, only make rules.', '=lanes lights one-way signs demolish', target=45, most=500000); l.scales = [1.45, 1.5, 1.55, 1.6]; l.start = 72; l.patience = 2
xs = (-170, 0, 170); g = lambda i, j: 'n%d%d' % (i, j)
for i, x in enumerate(xs):
    for j, y in enumerate((-150, 0, 150)): l.n(**{g(i, j): (x, y)})
for i in range(3):
    for j in range(3):
        if i < 2: l.r(g(i, j), g(i+1, j), speed=40)
        if j < 2: l.r(g(i, j), g(i, j+1), speed=40)
gates = dict(baker=(0, -380, 0, 0), smith=(170, -380, 2, 0), well=(-170, 380, 0, 2), mint=(0, 380, 1, 2), inn=(-420, 0, 0, 1), wall=(420, 0, 2, 1))
gates['baker'] = (-170, -380, 0, 0); gates['cellar'] = (170, 380, 2, 2)
for k, (x, y, i, j) in gates.items(): l.n(**{k: (x, y)}); l.r(k, g(i, j))
l.d('inn', 'wall', 260).d('baker', 'cellar', 120).d('smith', 'well', 120).d('baker', 'mint', 60).d('inn', 'smith', 60).d('wall', 'well', 60).d('mint', 'smith', 60)
for i in range(3):
    for j in range(3):
        if i < 2: l.tight(g(i, j), g(i+1, j), depth=50, end=14)
l.houses(3, gap=4)

l = L('doubles', 'Double trouble', 'fiveways', 'Two crossings with lights stand so close that each fills the other.', O, target=42, most=1000000)
l.n(west=(-400, 0), east=(400, 0), a=(-60, 0), b=(60, 0), theatre=(-60, -320), school=(-60, 320), library=(60, -320), pool=(60, 320)).lights('a', 'b')
l.path('west a b east').path('theatre a school').path('library b pool')
l.d('west', 'east', 230).d('theatre', 'pool', 130).d('school', 'library', 130).d('theatre', 'school', 60).d('library', 'pool', 60).d('west', 'library', 50).d('east', 'theatre', 50).houses(9, gap=20)
