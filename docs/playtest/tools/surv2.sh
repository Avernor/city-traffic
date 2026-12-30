w=$1; for k in $(awk "NR%4==$w" keys); do ./p s$w <<E
goto $k
wait 2
shot i-$k
press Normal
wait 2.5
shot n-$k
press Rush
wait 3
shot t-$k
wait 4
shot u-$k
test
shot r-$k
E
done > survey$w; echo finished >> survey$w
