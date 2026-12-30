extends RefCounted
# The same trial loop as native/kernel.hpp in GDScript, to compare speed. test.gd checks that both give the same sum.

const PER_LANE := 20
const DT := 0.2
const LANE_END := 450.0
const LOOP := 400.0

var x := PackedFloat64Array()
var v := PackedFloat64Array()
var a := PackedFloat64Array()
var steps_done := 0


func reset(n: int) -> void:
	x.resize(n)
	v.resize(n)
	a.resize(n)
	steps_done = 0
	for i in n:
		x[i] = LOOP - (i % PER_LANE) * 12.0
		v[i] = 5.0 + (i * 7 % 5)


func run(steps: int) -> float:
	var start := Time.get_ticks_usec()
	for s in steps:
		step()
	return (Time.get_ticks_usec() - start) / 1000.0


func step() -> void:
	var two_ab := 2.0 * sqrt(1.5 * 2.0)
	@warning_ignore("integer_division")
	var red := (steps_done / 100) % 2 == 0
	steps_done += 1
	var n := x.size()
	for i in n:
		var vi := v[i]
		var gap := 1.0e6
		var dv := 0.0
		if i % PER_LANE:
			gap = x[i - 1] - 4.5 - x[i]
			dv = vi - v[i - 1]
		elif red:
			gap = LANE_END - x[i]
			dv = vi
		var wanted := 2.0 + maxf(0.0, vi + vi * dv / two_ab)
		var r := vi / 13.9
		var q := wanted / maxf(gap, 0.1)
		a[i] = maxf(1.5 * (1.0 - r * r * r * r - q * q), -8.0)
	for i in n:
		var next := maxf(0.0, v[i] + a[i] * DT)
		x[i] += 0.5 * (v[i] + next) * DT
		v[i] = next
		if i % PER_LANE == 0 and x[i] > LANE_END and not red:
			for k in range(i, mini(i + PER_LANE, n)):
				x[k] -= LOOP


func sum() -> float:
	var s := 0.0
	for value in x:
		s += value
	return s
