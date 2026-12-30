import re
s=open('survey').read(); keys=open('keys').read().split(); d={}
for b in s.split('== ')[1:]: d[b.split()[0]]=b
for k in keys:
    if k not in d: continue
    b=d[k]
    st=re.search(r'^\[([\d., -]+)\]$',b,re.M); c=re.search(r'Congestion .*',b); a=re.search(r'\d+ of \d+ cars arrived',b); sl=re.search(r'Slowest route, (.*?): (.*)',b); sh=re.search(r'test shown for ([\d.]+)',b)
    ti=re.findall(r'L\[\d+,\d+\] (You solved it!|So close!|Not solved yet|The test cannot.*)',b)
    print(k,st and [round(float(x),1) for x in st[1].split(',')],sh and sh[1],ti,c and c[0][11:],a and a[0],sl and sl[2][:40])
