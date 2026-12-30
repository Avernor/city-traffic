w=$1; for k in $(awk "NR%4==$w" keys); do echo "== $k"; ./p s$w <<E
goto $k
wait 2
shot i-$k
press Normal
wait 2.5
eval [app.map.world.scale.x, app.map.farthest, app.map.core.driving(), app.map.core.waiting(), app.map.core.fed_up().size(), app.map.core.congestion_now(), app.map.core.target()]
shot n-$k
press Rush
wait 2.5
shot t-$k
test
text
shot r-$k
E
done > survey$w; echo finished >> survey$w
