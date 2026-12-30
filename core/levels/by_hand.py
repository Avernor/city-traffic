import os, kit
from kit import FromFile
FromFile('village', most=1000000, start=60)
FromFile('estate', most=1500000)
FromFile('oldtown', most=800000, start=78, scales=[1.2, 1.3, 1.4, 1.5])
kit.ALL['oldtown'].ideas = [open(os.path.join(kit.HERE, 'hand', f)).read() for f in ('oldtown-a.txt', 'oldtown-b.txt')]
FromFile('fiveways', most=1000000)
FromFile('river', most=3000000, tools='build demolish lanes one-way bridge')
