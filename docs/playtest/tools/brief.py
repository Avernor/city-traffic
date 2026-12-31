import re,sys
for b in sys.stdin.read().split('== ')[1:]:
    L=b.split('\n'); print('##',L[0])
    for l in L[1:]:
        if l.startswith('plan') : print('  ',l[:150])
        elif l.startswith('L['): print('   >',re.sub(r'L\[[\d,]+\] ','',l)[-90:])
        elif l.startswith('RESULT') or l.startswith('NO ') or 'SCRIPT' in l: print('   ',l[:230])
