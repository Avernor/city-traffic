cd /tmp/play; pkill -f /tmp/play/driver.gd; sleep 1; for w in s0 s1 s2 s3; do ./up.sh $w $1; done; sleep 6; for w in s0 s1 s2 s3; do printf 'press Play\nwait 3\n' | ./p $w | tail -1; done
