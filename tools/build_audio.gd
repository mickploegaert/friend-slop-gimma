extends SceneTree
## Generates the game's music, ambience loops and recorded-style sound effects
## as AudioStreamWAV resources (assets/audio/**.res). Pure synthesis: no
## samples, no licences. Re-run after changing a recipe:
##   Godot_console.exe --headless --path . --script res://tools/build_audio.gd
## Only the guitar stings (Sfx.STINGS), quick:
##   Godot_console.exe --headless --path . --script res://tools/build_audio.gd -- stings

const RATE := 22050

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var t := Time.get_ticks_msec()
	if "stings" in OS.get_cmdline_user_args():
		stings()
		print("Stings baked in %.1f s." % ((Time.get_ticks_msec() - t) / 1000.0))
		quit()
		return
	if "frontier" in OS.get_cmdline_user_args():  # only Red Creek's music, birds and horses
		music_frontier()
		sfx_bird()
		sfx_horse()
		print("Frontier audio baked in %.1f s." % ((Time.get_ticks_msec() - t) / 1000.0))
		quit()
		return
	music_island()
	music_frontier()
	music_casino()
	amb_waves()
	amb_wind()
	amb_night()
	amb_casino()
	sfx_files()
	sfx_bird()
	sfx_horse()
	stings()
	print("Audio built in %.1f s." % ((Time.get_ticks_msec() - t) / 1000.0))
	quit()


## Bakes Sfx's plucked-guitar stings so the game doesn't synthesise them at boot.
func stings() -> void:
	var sfx: Node = root.get_node("Sfx")
	for id in sfx.STINGS:
		ResourceSaver.save(sfx.sting(id), "res://assets/audio/sfx/%s.res" % id)


# ---------------------------------------------------------------- output

func save(buf: PackedFloat32Array, path: String, loop: bool, gain := 1.0) -> void:
	var peak := 0.0001
	for s in buf:
		peak = maxf(peak, absf(s))
	var scale := gain * 0.9 / peak  # normalise, then the gain sets the mix level
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i] * scale, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	ResourceSaver.save(w, path)


func buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Adds a note; samples past the end wrap around so loops are seamless.
func note(buf: PackedFloat32Array, start: float, dur: float, freq: float, amp: float, kind: String) -> void:
	var n := int(dur * RATE)
	var i0 := int(start * RATE)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match kind:
			"marimba":
				v = sin(TAU * freq * t) * exp(-t * 7.0) + 0.35 * sin(TAU * freq * 3.98 * t) * exp(-t * 22.0)
			"bass":
				v = (sin(TAU * freq * t) + 0.25 * sin(TAU * freq * 2.0 * t)) * exp(-t * 2.2) * minf(1.0, t * 200.0)
			"epiano":
				v = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 2.0 * t) * exp(-t * 6.0)) * exp(-t * 1.6) \
					* (1.0 + 0.15 * sin(TAU * 5.0 * t)) * minf(1.0, t * 300.0)
			"pluck":
				v = (sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 2.0 * t) + 0.2 * sin(TAU * freq * 3.0 * t)) * exp(-t * 5.0)
			"pad":
				v = (sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 1.003 * t)) * minf(1.0, t * 3.0) * minf(1.0, (dur - t) * 3.0)
		var idx := (i0 + i) % buf.size()
		buf[idx] += v * amp


## Percussion: kick, shaker, rim, ride, brush.
func drum(buf: PackedFloat32Array, start: float, kind: String, amp: float) -> void:
	var i0 := int(start * RATE)
	var dur: float = {"kick": 0.25, "shaker": 0.06, "rim": 0.05, "ride": 0.5, "brush": 0.18, "conga": 0.2}[kind]
	var n := int(dur * RATE)
	var hp := 0.0
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + w - last)  # crude high-pass
		last = w
		var v := 0.0
		match kind:
			"kick":
				v = sin(TAU * (50.0 + 90.0 * exp(-t * 30.0)) * t) * exp(-t * 14.0)
			"shaker":
				v = hp * exp(-t * 60.0) * 0.6
			"rim":
				v = (sin(TAU * 1700.0 * t) * 0.6 + hp * 0.4) * exp(-t * 90.0)
			"ride":
				v = (hp * 0.5 + sin(TAU * 3200.0 * t) * 0.1 + sin(TAU * 4700.0 * t) * 0.08) * exp(-t * 7.0)
			"brush":
				v = w * 0.4 * exp(-t * 22.0)
			"conga":
				v = sin(TAU * (210.0 + 60.0 * exp(-t * 40.0)) * t) * exp(-t * 16.0)
		buf[(i0 + i) % buf.size()] += v * amp


static func midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


# ---------------------------------------------------------------- music

## Sunny island loop: marimba arpeggios, plucked bass, shaker and congas.
func music_island() -> void:
	rng.seed = 11
	var beat := 60.0 / 104.0
	var bar := beat * 4.0
	var buf := buffer(bar * 8.0)
	# C  Am  F  G | C  Am  Dm  G   (MIDI roots + triads)
	var chords := [[48, 64, 67, 72], [45, 64, 69, 72], [41, 65, 69, 72], [43, 62, 67, 71],
		[48, 64, 67, 72], [45, 64, 69, 72], [50, 62, 65, 69], [43, 62, 65, 71]]
	var pattern := [0, 1, 2, 3, 2, 1, 2, 3]
	var scale := [72, 74, 76, 79, 81, 84]
	for b in 8:
		var c: Array = chords[b]
		var t0 := b * bar
		for i in 8:  # marimba eighths
			note(buf, t0 + i * beat / 2.0, 0.6, midi(c[1 + pattern[i] % 3] + (12 if pattern[i] == 3 else 0)), 0.16, "marimba")
		note(buf, t0, beat * 1.4, midi(c[0] - 12), 0.42, "bass")
		note(buf, t0 + beat * 1.5, beat, midi(c[0] - 12), 0.3, "bass")
		note(buf, t0 + beat * 2.5, beat, midi(c[0] - 5), 0.3, "bass")
		for i in 16:
			drum(buf, t0 + i * beat / 4.0, "shaker", 0.12 if i % 2 == 1 else 0.06)
		drum(buf, t0, "kick", 0.35)
		drum(buf, t0 + beat * 2.0, "kick", 0.3)
		drum(buf, t0 + beat * 1.5, "conga", 0.2)
		drum(buf, t0 + beat * 3.0, "conga", 0.22)
		drum(buf, t0 + beat * 3.5, "conga", 0.16)
		if b >= 4:  # a small pentatonic tune in the second half
			for i in 4:
				if rng.randf() < 0.75:
					note(buf, t0 + i * beat + (beat / 2.0 if rng.randf() < 0.3 else 0.0), beat * 1.5, midi(scale[rng.randi() % scale.size()]), 0.13, "pluck")
	save(buf, "res://assets/audio/music/island.res", true, 0.8)


## Red Creek outside (GDD §15 "western guitar / percussion"): a fingerpicked
## guitar over a loping bass and a clip-clop trot on the rim, in A minor.
func music_frontier() -> void:
	rng.seed = 31
	var beat := 60.0 / 92.0
	var bar := beat * 4.0
	var buf := buffer(bar * 8.0)
	# Am  G  F  E | Am  Dm  E  Am
	var chords := [[45, 57, 60, 64], [43, 55, 59, 62], [41, 57, 60, 65], [40, 56, 59, 64],
		[45, 57, 60, 64], [38, 57, 62, 65], [40, 56, 59, 64], [45, 57, 60, 64]]
	var pick := [0, 2, 1, 3, 2, 1, 3, 2]  # travis-style: bass, then the strings in turn
	var tune := [69, 72, 74, 76, 79, 81]
	for b in 8:
		var c: Array = chords[b]
		var t0 := b * bar
		for i in 8:
			var n: int = c[0] if pick[i] == 0 else c[pick[i]]
			note(buf, t0 + i * beat / 2.0, 0.9, midi(n), 0.2 if pick[i] == 0 else 0.13, "pluck")
		note(buf, t0, beat * 1.8, midi(c[0] - 12), 0.32, "bass")
		note(buf, t0 + beat * 2.0, beat * 1.8, midi(c[0] - 5), 0.26, "bass")
		for i in 4:  # clip-clop: a horse at a trot
			drum(buf, t0 + i * beat, "rim", 0.16)
			drum(buf, t0 + i * beat + beat * 0.32, "rim", 0.1)
		drum(buf, t0, "kick", 0.18)
		if b % 4 >= 2:  # a lonesome line on top, half the time
			for i in 3:
				if rng.randf() < 0.7:
					note(buf, t0 + i * beat * 1.33, beat * 2.0, midi(tune[rng.randi() % tune.size()]), 0.11, "pluck")
	save(buf, "res://assets/audio/music/frontier.res", true, 0.75)


## A songbird out on the frontier: a few quick rising chirps and a trill.
func sfx_bird() -> void:
	rng.seed = 41
	var bird := buffer(1.1)
	for c in 4:
		var s := c * 0.17 + (0.25 if c == 3 else 0.0)
		var dur := 0.09 if c < 3 else 0.3
		for i in int(dur * RATE):
			var t := float(i) / RATE
			var f := (2600.0 + 1400.0 * t / dur) if c < 3 else (3200.0 + 300.0 * sin(TAU * 38.0 * t))
			bird[int(s * RATE) + i] += sin(TAU * f * t) * sin(PI * t / dur) * (1.0 if c < 3 else 0.6)
	save(bird, "res://assets/audio/sfx/bird.res", false, 0.4)


## Horses (GDD §15 "horse sounds"): hoof clops, a snort, a whinny.
func sfx_horse() -> void:
	rng.seed = 53
	for v in 3:  # a hard hoof on dirt: a sharp knock and a dull thud
		save(_step(0.1, 0.09, 1600.0 + v * 150.0, 120.0 + v * 12.0), "res://assets/audio/sfx/hoof_%d.res" % v, false, 0.55)
	var snort := buffer(0.7)  # air blown through the nose, lips fluttering
	var lp := 0.0
	for i in int(0.6 * RATE):
		var t := float(i) / RATE
		var env := minf(1.0, t * 30.0) * exp(-t * 4.5)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.18
		snort[i] += lp * env * (0.6 + 0.4 * sin(TAU * 34.0 * t))
	save(snort, "res://assets/audio/sfx/horse_snort.res", false, 0.5)
	var whinny := buffer(1.4)  # up, a long shaky fall, a few nickers at the end
	for i in int(1.3 * RATE):
		var t := float(i) / RATE
		var f := (700.0 + 900.0 * t / 0.18) if t < 0.18 else (1600.0 - 800.0 * (t - 0.18) / 1.1)
		f += 70.0 * sin(TAU * 11.0 * t) * minf(1.0, t * 3.0)
		var env := minf(1.0, t * 20.0) * minf(1.0, (1.3 - t) * 4.0)
		var ph := TAU * f * t
		whinny[i] += (sin(ph) + 0.5 * sin(2.0 * ph) + 0.25 * sin(3.0 * ph)) * env * (0.7 + 0.3 * sin(TAU * 23.0 * t))
	save(whinny, "res://assets/audio/sfx/horse_whinny.res", false, 0.45)


## Lounge loop for the casino: swung electric piano, walking bass, ride cymbal.
func music_casino() -> void:
	rng.seed = 23
	var beat := 60.0 / 92.0
	var bar := beat * 4.0
	var buf := buffer(bar * 8.0)
	var swing := beat * 0.66
	# Dm9  G13  Cmaj9  A7  (x2)
	var chords := [[38, 53, 57, 60, 64], [43, 53, 59, 64, 69], [36, 52, 55, 59, 62], [45, 55, 61, 64, 67]]
	for b in 8:
		var c: Array = chords[b % 4]
		var t0 := b * bar
		for i in range(1, 5):
			note(buf, t0, beat * 2.0, midi(c[i]), 0.1, "epiano")
			note(buf, t0 + beat + swing, beat * 1.5, midi(c[i]), 0.07, "epiano")
		var walk := [c[0], c[0] + 7, c[0] + 12, c[0] + 10]
		for i in 4:
			note(buf, t0 + i * beat, beat, midi(walk[i]), 0.35, "bass")
		for i in 4:
			drum(buf, t0 + i * beat, "ride", 0.12)
			if i % 2 == 1:
				drum(buf, t0 + i * beat + swing, "ride", 0.08)
				drum(buf, t0 + i * beat, "brush", 0.18)
	save(buf, "res://assets/audio/music/casino.res", true, 0.75)


# ---------------------------------------------------------------- ambience

func amb_waves() -> void:
	rng.seed = 3
	var buf := buffer(16.0)
	var n := buf.size()
	var brown := 0.0
	var lp := 0.0
	var swells := [0.0, 5.3, 10.9]
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		brown = clampf(brown * 0.995 + w * 0.06, -1.0, 1.0)
		lp += (w - lp) * 0.08
		var env := 0.25
		for s in swells:
			var d := fposmod(t - s, 16.0)
			env += (minf(1.0, d / 1.6) * exp(-maxf(0.0, d - 1.6) / 1.8)) * 0.9
		buf[i] = brown * env + lp * env * 0.35
	_crossfade_loop(buf, 0.5)
	save(buf, "res://assets/audio/ambience/waves.res", true, 0.7)


func amb_wind() -> void:
	rng.seed = 5
	var buf := buffer(12.0)
	var a := 0.0
	var b := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var gust := 0.55 + 0.45 * sin(TAU * t / 12.0) * sin(TAU * t / 4.0 + 1.0)
		var cutoff := 0.01 + 0.03 * gust
		a += (rng.randf_range(-1.0, 1.0) - a) * cutoff
		b += (a - b) * cutoff
		buf[i] = b * gust
	_crossfade_loop(buf, 0.5)
	save(buf, "res://assets/audio/ambience/wind.res", true, 0.6)


func amb_night() -> void:
	rng.seed = 9
	var buf := buffer(8.0)
	var t := 0.0
	while t < 7.6:
		var f := rng.randf_range(4200.0, 5000.0)
		for k in rng.randi_range(3, 5):
			var s := t + k * 0.05
			for i in int(0.025 * RATE):
				var x := float(i) / RATE
				buf[(int(s * RATE) + i) % buf.size()] += sin(TAU * f * x) * sin(PI * x / 0.025) * 0.3
		t += rng.randf_range(0.25, 0.9)
	save(buf, "res://assets/audio/ambience/night.res", true, 0.4)


func amb_casino() -> void:
	rng.seed = 13
	var buf := buffer(12.0)
	var voices := []
	for v in 7:
		voices.append({"lp": 0.0, "lp2": 0.0, "rate": rng.randf_range(3.0, 6.0), "ph": rng.randf() * TAU, "c": rng.randf_range(0.03, 0.07)})
	for i in buf.size():
		var t := float(i) / RATE
		var s := 0.0
		for v in voices:
			v.lp += (rng.randf_range(-1.0, 1.0) - v.lp) * v.c
			v.lp2 += (v.lp - v.lp2) * v.c
			s += v.lp2 * maxf(0.0, sin(TAU * v.rate * t + v.ph)) * (0.6 + 0.4 * sin(TAU * t / 6.0 + v.ph))
		buf[i] = s
	_crossfade_loop(buf, 0.4)
	for k in 10:  # chips clinking
		var s := rng.randf_range(0.0, 11.5)
		for j in 2:
			note(buf, s + j * 0.06, 0.15, rng.randf_range(2600.0, 3400.0), 0.05, "marimba")
	for j in 6:  # a distant slot machine win
		note(buf, 7.0 + j * 0.09, 0.3, midi(84 + [0, 4, 7, 12, 7, 12][j]), 0.04, "marimba")
	save(buf, "res://assets/audio/ambience/casino.res", true, 0.55)


func _crossfade_loop(buf: PackedFloat32Array, seconds: float) -> void:
	var n := int(seconds * RATE)
	var size := buf.size()
	for i in n:  # blend the tail into the head
		var k := float(i) / n
		buf[i] = buf[i] * k + buf[size - n + i] * (1.0 - k)
	buf.resize(size - n)


# ---------------------------------------------------------------- one-shots

func sfx_files() -> void:
	rng.seed = 17
	for v in 3:
		save(_step(0.14, 0.035, 900.0, 0.0), "res://assets/audio/sfx/step_sand_%d.res" % v, false, 0.5)
		save(_step(0.08, 0.15, 2800.0, 180.0), "res://assets/audio/sfx/step_stone_%d.res" % v, false, 0.55)
		save(_step(0.12, 0.06, 1200.0, 95.0), "res://assets/audio/sfx/step_wood_%d.res" % v, false, 0.6)
		save(_step(0.1, 0.02, 600.0, 0.0), "res://assets/audio/sfx/step_carpet_%d.res" % v, false, 0.35)
	save(_step(0.22, 0.05, 700.0, 70.0), "res://assets/audio/sfx/land.res", false, 0.7)
	# seagull: a few falling calls
	var gull := buffer(1.3)
	for c in 3:
		var s := c * 0.38
		for i in int(0.32 * RATE):
			var t := float(i) / RATE
			var f := 1900.0 - 900.0 * t / 0.32 + 60.0 * sin(TAU * 28.0 * t)
			var env := sin(PI * t / 0.32)
			gull[int(s * RATE) + i] += (sin(TAU * f * t) + 0.4 * sin(TAU * 2.0 * f * t) + 0.2 * sin(TAU * 3.0 * f * t)) * env * (0.7 if c == 2 else 1.0)
	save(gull, "res://assets/audio/sfx/seagull.res", false, 0.45)
	# shop bell: two inharmonic strikes
	var bell := buffer(1.4)
	for s in [0.0, 0.18]:
		for p in [[1.0, 1.0], [2.76, 0.5], [5.4, 0.25], [8.9, 0.1]]:
			note(bell, s, 1.2, 1320.0 * p[0], 0.2 * p[1], "marimba")
	save(bell, "res://assets/audio/sfx/shop_bell.res", false, 0.5)
	# cash register: clack + bell
	var reg := buffer(0.9)
	drum(reg, 0.0, "rim", 0.8)
	drum(reg, 0.05, "rim", 0.6)
	drum(reg, 0.09, "shaker", 0.8)
	for p in [[1.0, 1.0], [2.4, 0.4], [4.1, 0.2]]:
		note(reg, 0.14, 0.7, 2100.0 * p[0], 0.25 * p[1], "marimba")
	save(reg, "res://assets/audio/sfx/register.res", false, 0.55)
	# door: knock of wood + short creak
	var door := buffer(0.6)
	drum(door, 0.0, "conga", 0.7)
	for i in int(0.35 * RATE):
		var t := float(i) / RATE
		door[int(0.05 * RATE) + i] += sin(TAU * (300.0 + 200.0 * t) * t + 3.0 * sin(TAU * 31.0 * t)) * sin(PI * t / 0.35) * 0.25
	save(door, "res://assets/audio/sfx/door.res", false, 0.5)


## A footstep: noise burst through a low-pass, plus an optional body thump.
func _step(dur: float, attack_noise: float, cutoff: float, thump_hz: float) -> PackedFloat32Array:
	var buf := buffer(dur)
	var lp := 0.0
	var k := clampf(cutoff / RATE * TAU, 0.01, 0.9)
	for i in buf.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		var env := exp(-t / (dur * 0.3))
		var v := lp * env + rng.randf_range(-1.0, 1.0) * attack_noise * exp(-t * 200.0)
		if thump_hz > 0.0:
			v += sin(TAU * thump_hz * t) * exp(-t * 40.0) * 0.6
		buf[i] = v
	return buf
