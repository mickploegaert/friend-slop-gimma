class_name NpcModel
extends RefCounted
## Builds an NPC's low-poly body at runtime from a "look" (proportions, skin,
## hair, face, clothes, accessories), so the population varies per person and
## per role. Parts keep the node names npc.gd animates:
##   Body/Torso, Body/Head, Body/Hat, Body/ArmL|ArmR (shoulder pivots, child
##   "Arm"), Body/LegL|LegR (hip pivots, child "Leg").
## Faceted lofts (octagonal rings) give the flat-shaded style of the props.

const SKINS := [Color(0.96, 0.8, 0.66), Color(0.89, 0.67, 0.51), Color(0.77, 0.54, 0.38), Color(0.62, 0.41, 0.27),
	Color(0.46, 0.3, 0.2), Color(0.34, 0.22, 0.15)]
const HAIRS := [Color(0.06, 0.05, 0.05), Color(0.15, 0.1, 0.06), Color(0.3, 0.19, 0.1), Color(0.6, 0.43, 0.22),
	Color(0.56, 0.55, 0.53), Color(0.86, 0.85, 0.82)]
const SHIRTS := [Color(0.3, 0.55, 0.8), Color(0.92, 0.88, 0.78), Color(0.35, 0.62, 0.42), Color(0.85, 0.32, 0.3),
	Color(0.95, 0.78, 0.32), Color(0.55, 0.42, 0.7), Color(0.2, 0.62, 0.64)]
const PANTS := [Color(0.72, 0.65, 0.48), Color(0.2, 0.22, 0.28), Color(0.88, 0.87, 0.82), Color(0.28, 0.38, 0.58), Color(0.4, 0.32, 0.24)]
const HAWAII := [Color(0.95, 0.38, 0.62), Color(0.15, 0.55, 0.85), Color(0.95, 0.55, 0.12), Color(0.2, 0.66, 0.45), Color(0.85, 0.22, 0.22)]
const BLACK := Color(0.06, 0.06, 0.07)
const WHITE := Color(0.95, 0.94, 0.9)
const GOLD := Color(1.0, 0.78, 0.3)

static var _mats := {}
## Out West the hats come from the Low Poly Wild West kit (clutter/hat_*): look
## name -> kit model. Surface 0 is the felt (takes the wearer's hat colour),
## surface 1 the band. Island hats (straw, cap, police...) stay hand-built.
const KIT_HATS := {"cowboy": "hat_a", "fedora": "hat_b", "top": "hat_c"}
const KIT_HAT_Y := 1.79  ## brim on the brow
const KIT_HAT_SCALE := 1.1
static var _hat_scenes := {}
## Red Creek sets this: everybody dresses for the frontier (see _westernize).
static var western := false


static func mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
		_plain[m] = true
	return _mats[key]


## Materials made by mat(): plain colours nobody changes, so Parts.commit()
## paints them as vertex colours on one shared material per finish (matte,
## satin, metal) - a body part is 1-3 draw calls instead of one per colour.
static var _plain := {}
static var _finishes := {}


static func finish(m: StandardMaterial3D) -> StandardMaterial3D:
	var kind := 2 if m.metallic > 0.3 else (1 if m.roughness < 0.7 else 0)
	if not _finishes.has(kind):
		var f := StandardMaterial3D.new()
		f.vertex_color_use_as_albedo = true
		f.vertex_color_is_srgb = true
		f.roughness = [0.9, 0.55, 0.4][kind]
		f.metallic = [0.0, 0.0, 0.6][kind]
		_finishes[kind] = f
	return _finishes[kind]


## The look of one NPC: stable for a seed, styled by the profile's role.
static func make_look(profile: NpcProfile, seed: int, shirt_override := Color(0, 0, 0, 0), outfit := "") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var role := profile.role
	var lk := {
		"height": r.randf_range(0.95, 1.05), "width": r.randf_range(0.93, 1.08),
		"belly": r.randf() * (1.0 if role in [NpcProfile.Role.RESIDENT, NpcProfile.Role.TOURIST, NpcProfile.Role.MERCHANT] else 0.35),
		"skin": SKINS[r.randi() % SKINS.size()], "hair": HAIRS[r.randi() % HAIRS.size()],
		"hair_style": ["bald", "short", "short", "quiff", "curly", "long", "bun", "short"][r.randi() % 8],
		"facial": "none", "shirt": profile.shirt_color, "pants": profile.pants_color,
		"top": "tshirt", "sleeves": "short", "legs": "long", "shoes": "shoes",
		"hat": "none", "hat_color": profile.hat_color, "glasses": false, "extras": [],
	}
	if lk.hair_style in ["short", "quiff", "bald", "curly"] and r.randf() < 0.4:
		lk.facial = ["mustache", "beard", "stubble"][r.randi() % 3]
	match role:
		NpcProfile.Role.TOURIST:
			lk.top = "hawaii"
			lk.shirt = HAWAII[r.randi() % HAWAII.size()]
			lk.legs = "shorts"
			lk.pants = [profile.pants_color, PANTS[0], PANTS[3]][r.randi() % 3]
			lk.shoes = "socks" if r.randf() < 0.5 else "sandals"
			lk.glasses = r.randf() < 0.6
			lk.skin = (lk.skin as Color).lerp(Color(0.95, 0.52, 0.42), 0.3)  # sunburnt
			if profile.hat:
				lk.hat = "bucket" if r.randf() < 0.5 else "straw"
			if r.randf() < 0.55:
				lk.extras.append("camera")
		NpcProfile.Role.RESIDENT:
			lk.top = ["tshirt", "polo", "tshirt", "shirt"][r.randi() % 4]
			if r.randf() < 0.65:
				lk.shirt = SHIRTS[r.randi() % SHIRTS.size()]
			lk.legs = "shorts" if r.randf() < 0.35 else "long"
			if r.randf() < 0.6:
				lk.pants = PANTS[r.randi() % PANTS.size()]
			lk.shoes = "sandals" if r.randf() < 0.3 else "shoes"
			if profile.hat and r.randf() < 0.65:
				lk.hat = "straw"
		NpcProfile.Role.MERCHANT:
			lk.top = "shirt"
			if profile.id == "merchant_shady":
				lk.top = "suit"
				lk.glasses = true
				lk.hat = "fedora" if profile.hat else "none"
			else:
				lk.extras.append("apron")
				lk.hat = "straw" if profile.hat else "none"
		NpcProfile.Role.CASINO_STAFF:
			lk.top = "barman"
			lk.hair_style = ["short", "quiff", "bun", "short"][r.randi() % 4]
			lk.facial = "mustache" if r.randf() < 0.3 else "none"
		NpcProfile.Role.GUARD:
			lk.top = "suit"
			lk.glasses = true
			lk.hair_style = ["bald", "short"][r.randi() % 2]
			lk.width = (lk.width as float) * 1.14
			lk.height = maxf(lk.height, 1.02)
			lk.extras.append("earpiece")
		NpcProfile.Role.CRIMINAL:
			lk.top = "tank"
			lk.extras.append("chain")
			if profile.hat:
				lk.hat = "cap_back"
		NpcProfile.Role.POLICE:
			lk.top = "uniform"
			lk.hat = "police" if profile.hat else "none"
			lk.extras.append_array(["badge", "belt"])
			lk.shoes = "boots"
	if outfit == "dealer":
		lk.top = "dealer"
	if lk.top in ["suit", "dealer", "uniform", "barman"]:
		lk.sleeves = "long"
	elif lk.top == "tank":
		lk.sleeves = "none"
	elif lk.top == "shirt" and r.randf() < 0.5:
		lk.sleeves = "long"
	if shirt_override.a > 0.0:
		lk.shirt = shirt_override
	if lk.hat == "straw" and profile.hat_color == Color(1, 1, 1):
		lk.hat_color = Color(0.92, 0.85, 0.65)
	if western:
		_westernize(lk, profile.role, r, outfit)
	return lk


## BOUNTY: frontier clothes for Red Creek. Tourists become drifters, police
## become deputies with a star, criminals wear bandanas and dusters.
const LEATHER := [Color(0.36, 0.25, 0.15), Color(0.25, 0.18, 0.12), Color(0.5, 0.38, 0.24), Color(0.15, 0.12, 0.1), Color(0.62, 0.52, 0.38)]
const PRAIRIE := [Color(0.62, 0.24, 0.18), Color(0.82, 0.76, 0.62), Color(0.36, 0.42, 0.5), Color(0.45, 0.5, 0.32), Color(0.72, 0.56, 0.32), Color(0.9, 0.88, 0.82)]


static func _westernize(lk: Dictionary, role: int, r: RandomNumberGenerator, outfit: String) -> void:
	lk.glasses = false
	lk.extras.erase("camera")
	lk.extras.erase("earpiece")
	lk.legs = "long"
	lk.shoes = "boots"
	lk.pants = [Color(0.3, 0.24, 0.18), Color(0.22, 0.24, 0.3), Color(0.45, 0.36, 0.26)][r.randi() % 3]
	if outfit == "dealer":
		lk.hat = "none"
		return
	if lk.top in ["hawaii", "tshirt", "polo", "tank"]:
		lk.top = "shirt"
		lk.shirt = PRAIRIE[r.randi() % PRAIRIE.size()]
	lk.sleeves = "long"
	lk.hat_color = LEATHER[r.randi() % LEATHER.size()]
	lk.hat = "cowboy" if r.randf() < 0.75 else ("fedora" if r.randf() < 0.5 else "none")
	if r.randf() < 0.45:
		lk.extras.append("vest")
	match role:
		NpcProfile.Role.POLICE, NpcProfile.Role.GUARD:
			lk.top = "shirt"
			lk.hat = "cowboy"
			lk.extras.erase("belt")
			lk.extras.append_array(["vest", "holster", "badge"])
		NpcProfile.Role.CRIMINAL:
			lk.hat = "cowboy"
			lk.hat_color = Color(0.1, 0.09, 0.08)
			lk.extras.append_array(["bandana", "holster"])
			lk.facial = ["stubble", "beard", "mustache"][r.randi() % 3]
		NpcProfile.Role.MERCHANT:  # shopkeepers: bareheaded, a gambler's hat or a top hat
			lk.hat = ["none", "fedora", "top"][r.randi() % 3]
			if lk.hat == "top":
				lk.hat_color = Color(0.11, 0.1, 0.1)
			if not "apron" in lk.extras:
				lk.extras.append("apron")


## Replaces whatever is under `body` with a model of look `lk`. The shirt
## surfaces use `shirt` (per NPC, so a hit can flash it).
static func build(body: Node3D, lk: Dictionary, shirt: StandardMaterial3D) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var w: float = lk.width
	var belly: float = lk.belly
	var skin := mat(lk.skin)
	var skin_dark := mat((lk.skin as Color).darkened(0.12))
	var pants := mat(lk.pants, 0.9)
	var hair := mat(lk.hair, 0.95)
	var black := mat(BLACK, 0.6)
	var white := mat(WHITE)
	var gold := mat(GOLD, 0.35, 0.6)
	shirt.albedo_color = lk.shirt
	var top: String = lk.top
	# ----- torso
	var t := Parts.new()
	var chest := [[0.96, 0.168 * w, 0.118 + belly * 0.02], [1.1, 0.165 * w + belly * 0.025, 0.124 + belly * 0.065],
		[1.27, 0.186 * w, 0.128 + belly * 0.03], [1.42, 0.205 * w, 0.122], [1.5, 0.172 * w, 0.1], [1.545, 0.075, 0.07]]
	t.loft(pants, [[0.84, 0.163 * w, 0.108], [0.99, 0.17 * w, 0.116 + belly * 0.02]], 8, false, true)
	t.loft(shirt, chest, 8, true, false)
	var fz := func(y: float) -> float: return Parts.ring_depth(chest, y)
	if lk.legs == "long" or "belt" in lk.extras or top in ["uniform", "suit", "dealer", "barman"]:
		t.loft(mat(Color(0.18, 0.12, 0.08) if top != "uniform" else BLACK, 0.6), [[0.955, 0.172 * w, 0.121 + belly * 0.02], [0.995, 0.174 * w, 0.123 + belly * 0.02]], 8, false, false)
		t.box(gold if top == "uniform" else mat(Color(0.7, 0.62, 0.45), 0.4, 0.5), Vector3(0, 0.975, fz.call(0.975) + 0.008), Vector3(0.05, 0.035, 0.012))
	var front := func(y: float, lift: float) -> float: return fz.call(y) + lift
	## Panel on the chest from (x half width hw0 at y0) to (hw1 at y1), following the torso's bulge.
	var panel := func(m: Material, hw0: float, y0: float, hw1: float, y1: float, lift: float) -> void:
		var n := maxi(2, ceili(absf(y0 - y1) / 0.04))
		for i in n:
			var ka := float(i) / n
			var kb := float(i + 1) / n
			var ya := lerpf(y0, y1, ka)
			var yb := lerpf(y0, y1, kb)
			var wa := lerpf(hw0, hw1, ka)
			var wb := lerpf(hw0, hw1, kb)
			var za: float = fz.call(ya) + lift
			var zb: float = fz.call(yb) + lift
			t.quad(m, Vector3(-wa, ya, za), Vector3(wa, ya, za), Vector3(wb, yb, zb), Vector3(-wb, yb, zb), Vector3.BACK)
	match top:
		"polo", "shirt", "hawaii":
			for s in [-1.0, 1.0]:  # collar points
				t.box(shirt if top != "polo" else mat((lk.shirt as Color).lightened(0.25)), Vector3(s * 0.04, 1.5, front.call(1.5, 0.0) - 0.01), Vector3(0.06, 0.02, 0.06), Basis(Vector3.FORWARD, s * 0.5))
			for i in (3 if top == "polo" else 5):  # buttons
				t.box(white, Vector3(0, 1.44 - i * 0.09, front.call(1.44 - i * 0.09, 0.004)), Vector3(0.012, 0.012, 0.006))
			if top == "hawaii":
				var rr := RandomNumberGenerator.new()
				rr.seed = int(lk.height * 10000)
				var petals := [mat(WHITE), mat(Color(1.0, 0.85, 0.25)), mat((lk.shirt as Color).darkened(0.35))]
				for i in 30:
					var y := rr.randf_range(1.0, 1.42)
					var side := 1.0 if i % 2 == 0 else -1.0
					var x := rr.randf_range(-0.13, 0.13) * w
					var z: float = (fz.call(y) + 0.003) * side
					var m: StandardMaterial3D = petals[i % 3]
					t.box(m, Vector3(x, y, z), Vector3(0.035, 0.035, 0.004), Basis(Vector3.BACK, rr.randf() * PI))
					t.box(m, Vector3(x, y, z), Vector3(0.035, 0.035, 0.004), Basis(Vector3.BACK, rr.randf() * PI))
		"tshirt", "tank":
			t.loft(skin, [[1.5, 0.06, 0.05, 0.035], [1.535, 0.072, 0.06, 0.03]], 8, false, false)  # neckline
		"suit", "dealer", "barman", "uniform":
			if top != "uniform":
				panel.call(white, 0.07, 1.52, 0.015, 1.2, 0.003)
			if top == "suit":
				t.box(mat(Color(0.45, 0.06, 0.1), 0.6), Vector3(0, 1.36, front.call(1.36, 0.008)), Vector3(0.035, 0.24, 0.008))
				for s in [-1.0, 1.0]:  # lapels
					t.box(mat((lk.shirt as Color).lightened(0.08)), Vector3(s * 0.065, 1.42, front.call(1.42, 0.006)), Vector3(0.03, 0.17, 0.008), Basis(Vector3.BACK, s * 0.35))
			elif top != "uniform":
				t.box(mat(Color(0.7, 0.05, 0.1), 0.5), Vector3(0, 1.48, front.call(1.48, 0.01)), Vector3(0.1, 0.035, 0.02))  # bow tie
				t.box(gold, Vector3(0.12 * w, 1.36, front.call(1.36, 0.004)), Vector3(0.06, 0.02, 0.006))  # name tag
			if top == "uniform":
				for s in [-1.0, 1.0]:  # pockets and epaulettes
					t.box(mat((lk.shirt as Color).darkened(0.12)), Vector3(s * 0.08 * w, 1.34, front.call(1.34, 0.004)), Vector3(0.08, 0.07, 0.006))
					t.box(mat((lk.shirt as Color).darkened(0.3)), Vector3(s * 0.17 * w, 1.5, 0), Vector3(0.08, 0.015, 0.09))
				for i in 4:
					t.box(white, Vector3(0, 1.44 - i * 0.12, front.call(1.44 - i * 0.12, 0.004)), Vector3(0.012, 0.012, 0.006))
	if "apron" in lk.extras or top == "barman":
		var ac := mat(WHITE if top != "barman" else BLACK)
		t.quad(ac, Vector3(-0.15 * w, 1.02, front.call(1.02, 0.012)), Vector3(0.15 * w, 1.02, front.call(1.02, 0.012)),
			Vector3(0.16 * w, 0.62, front.call(1.0, 0.03)), Vector3(-0.16 * w, 0.62, front.call(1.0, 0.03)), Vector3.BACK)
		t.box(ac, Vector3(0, 1.0, 0), Vector3(0.36 * w, 0.03, 0.24 + belly * 0.05))  # apron string
		if top != "barman":
			panel.call(ac, 0.1, 1.42, 0.13 * w, 1.0, 0.008)
	if "bandana" in lk.extras:  # knotted around the neck
		t.loft(mat(Color(0.62, 0.12, 0.1), 0.95), [[1.5, 0.1, 0.085], [1.56, 0.085, 0.075]], 8, false, false)
		t.box(mat(Color(0.62, 0.12, 0.1), 0.95), Vector3(0, 1.46, 0.08), Vector3(0.09, 0.08, 0.02), Basis(Vector3.RIGHT, 0.3))
	if "holster" in lk.extras:  # gun belt with a holster on the right hip
		var leather := mat(Color(0.33, 0.2, 0.11), 0.7)
		t.loft(leather, [[0.9, 0.185 * w + 0.01, 0.135], [0.95, 0.185 * w + 0.01, 0.135]], 10, false, false)
		t.box(leather, Vector3(0.2 * w, 0.8, 0.02), Vector3(0.05, 0.2, 0.09))
		t.box(mat(Color(0.75, 0.62, 0.3), 0.4, 0.6), Vector3(0, 0.925, 0.14), Vector3(0.06, 0.045, 0.012))
	if "vest" in lk.extras:  # open waistcoat over the shirt
		var vm := mat(Color(0.22, 0.17, 0.13), 0.85)
		for side in [-1.0, 1.0]:
			t.box(vm, Vector3(side * 0.1 * w, 1.22, 0.115 + belly * 0.03), Vector3(0.11 * w, 0.5, 0.025), Basis(Vector3.FORWARD, side * 0.05))
		t.box(vm, Vector3(0, 1.22, -0.12), Vector3(0.36 * w, 0.5, 0.02))
	if "badge" in lk.extras:
		t.box(gold, Vector3(-0.09 * w, 1.36, front.call(1.36, 0.008)), Vector3(0.04, 0.05, 0.008), Basis(Vector3.BACK, 0.785))
	if "chain" in lk.extras:
		for i in 9:
			var k := i / 8.0
			var x := lerpf(-0.07, 0.07, k)
			var y := 1.5 - sin(k * PI) * 0.12
			t.box(gold, Vector3(x, y, front.call(y, 0.008)), Vector3(0.018, 0.018, 0.01), Basis(Vector3.BACK, 0.785))
	if "camera" in lk.extras:
		t.box(black, Vector3(0, 1.24, front.call(1.24, 0.04)), Vector3(0.11, 0.07, 0.05))
		t.box(mat(Color(0.3, 0.3, 0.32), 0.3, 0.6), Vector3(0, 1.24, front.call(1.24, 0.075)), Vector3(0.045, 0.045, 0.03))
		for s in [-1.0, 1.0]:
			t.quad(black, Vector3(s * 0.065, 1.53, front.call(1.5, -0.02)), Vector3(s * 0.08, 1.53, front.call(1.5, -0.02)),
				Vector3(s * 0.05, 1.26, front.call(1.26, 0.03)), Vector3(s * 0.04, 1.26, front.call(1.26, 0.03)), Vector3.BACK)
	_part(body, "Torso", t)
	# ----- head
	var h := Parts.new()
	var head := [[1.56, 0.065, 0.07, 0.012], [1.62, 0.094, 0.1, 0.008], [1.7, 0.104, 0.112, 0.0], [1.8, 0.1, 0.108, -0.004], [1.865, 0.072, 0.082, -0.008]]
	h.loft(skin, [[1.5, 0.05, 0.05, 0.0], [1.6, 0.048, 0.05, -0.01]], 8, false, false)  # neck
	h.loft(skin, head, 8, true, true)
	var hz := func(y: float) -> float: return Parts.ring_depth(head, y)
	var eye_white := mat(Color(0.98, 0.97, 0.94), 0.4)
	for s in [-1.0, 1.0]:
		h.box(eye_white, Vector3(s * 0.042, 1.722, hz.call(1.722) + 0.002), Vector3(0.042, 0.026, 0.004))
		h.box(black, Vector3(s * 0.042, 1.721, hz.call(1.722) + 0.004), Vector3(0.02, 0.024, 0.004))
		h.box(hair, Vector3(s * 0.043, 1.752, hz.call(1.752) + 0.004), Vector3(0.046, 0.011, 0.008), Basis(Vector3.BACK, s * -0.12))
		h.box(skin, Vector3(s * 0.108, 1.7, -0.005), Vector3(0.022, 0.055, 0.04))  # ears
	h.box(skin_dark, Vector3(0, 1.688, hz.call(1.688) + 0.014), Vector3(0.034, 0.055, 0.03))  # nose
	h.box(mat(Color(0.45, 0.16, 0.14), 0.7), Vector3(0, 1.632, hz.call(1.632) + 0.002), Vector3(0.05, 0.011, 0.005))  # mouth
	var style: String = lk.hair_style
	if style != "bald":
		h.loft(hair, [[1.785, 0.109, 0.117, -0.006], [1.84, 0.103, 0.11, -0.008], [1.888, 0.076, 0.086, -0.012]], 8, true, false)
		h.box(hair, Vector3(0, 1.73, -0.1), Vector3(0.19, 0.13, 0.03))  # back of the head
		for s in [-1.0, 1.0]:
			h.box(hair, Vector3(s * 0.103, 1.75, -0.03), Vector3(0.016, 0.07, 0.13))
	else:
		h.box(hair, Vector3(0, 1.72, -0.108), Vector3(0.17, 0.05, 0.02))
		for s in [-1.0, 1.0]:
			h.box(hair, Vector3(s * 0.104, 1.73, -0.04), Vector3(0.012, 0.045, 0.11))
	match style:
		"quiff":
			h.box(hair, Vector3(0, 1.882, 0.07), Vector3(0.15, 0.05, 0.07), Basis(Vector3.RIGHT, -0.35))
		"curly":
			var rr := RandomNumberGenerator.new()
			rr.seed = int(lk.width * 10000)
			for i in 14:
				var a := TAU * i / 14.0
				var up := 0.3 + 0.5 * float(i % 3) / 2.0
				var p := Vector3(cos(a) * 0.1 * (1.0 - up * 0.4), 1.8 + up * 0.09, sin(a) * 0.11 * (1.0 - up * 0.4) - 0.01)
				h.box(hair, p, Vector3.ONE * rr.randf_range(0.055, 0.07), Basis(Vector3(rr.randf(), rr.randf(), rr.randf()).normalized(), rr.randf() * PI))
		"long":
			h.box(hair, Vector3(0, 1.62, -0.105), Vector3(0.2, 0.3, 0.045))
			for s in [-1.0, 1.0]:
				h.box(hair, Vector3(s * 0.106, 1.67, -0.035), Vector3(0.022, 0.2, 0.12))
		"bun":
			h.box(hair, Vector3(0, 1.84, -0.115), Vector3(0.08, 0.08, 0.08), Basis(Vector3.UP, 0.785))
	match lk.facial:
		"mustache":
			h.box(hair, Vector3(0, 1.65, hz.call(1.65) + 0.008), Vector3(0.075, 0.02, 0.016))
		"beard", "stubble":
			var bm := hair if lk.facial == "beard" else mat((lk.skin as Color).lerp(lk.hair, 0.45), 0.95)
			var thick := 0.018 if lk.facial == "beard" else 0.004
			h.loft(bm, [[1.555, 0.06 + thick, 0.07 + thick, 0.014], [1.62, 0.097 + thick, 0.103 + thick, 0.008], [1.66, 0.103 + thick * 0.5, 0.11, 0.004]], 8, true, false)
			h.box(skin, Vector3(0, 1.632, hz.call(1.632) + thick + 0.001), Vector3(0.05, 0.016, 0.006))  # lips stay visible
			h.box(mat(Color(0.45, 0.16, 0.14), 0.7), Vector3(0, 1.632, hz.call(1.632) + thick + 0.003), Vector3(0.045, 0.01, 0.004))
	if lk.glasses:
		h.box(black, Vector3(0, 1.724, hz.call(1.724) + 0.01), Vector3(0.17, 0.036, 0.012))
		for s in [-1.0, 1.0]:
			h.box(black, Vector3(s * 0.1, 1.73, 0.04), Vector3(0.008, 0.012, 0.13))
	if "earpiece" in lk.extras:
		h.box(black, Vector3(0.112, 1.69, 0.0), Vector3(0.012, 0.03, 0.02))
		h.box(mat(Color(0.8, 0.8, 0.8), 0.3), Vector3(0.11, 1.6, -0.02), Vector3(0.005, 0.16, 0.005), Basis(Vector3.RIGHT, 0.2))
	var hm := _part(body, "Head", h)
	hm.position = Vector3(0, 1.62, 0)  # scale the head about the neck
	hm.scale = Vector3.ONE * 1.08
	hm.mesh = h.commit(Vector3(0, -1.62, 0))
	# ----- hat
	if western and KIT_HATS.has(lk.hat):
		_kit_hat(body, lk)
		lk = lk.duplicate()
		lk.hat = "none"  # skip the hand-built one below
	var hc := mat(lk.hat_color, 0.9)
	var ht := Parts.new()
	match lk.hat:
		"cowboy":  # wide brim curled up at the sides, pinched crown with a band
			ht.loft(hc, [[1.858, 0.3, 0.31, 0.0], [1.868, 0.3, 0.31, 0.0]], 14, true, true)
			for side in [-1.0, 1.0]:
				ht.box(hc, Vector3(side * 0.29, 1.885, 0.0), Vector3(0.03, 0.05, 0.36), Basis(Vector3.BACK, side * 0.6))
			ht.loft(hc, [[1.862, 0.118, 0.13], [1.95, 0.112, 0.124], [1.995, 0.1, 0.11], [2.01, 0.05, 0.07]], 10, true, false)
			ht.box(mat((lk.hat_color as Color).darkened(0.25), 0.9), Vector3(0, 2.0, 0.0), Vector3(0.03, 0.03, 0.2))
			ht.loft(mat(Color(0.12, 0.09, 0.07)), [[1.866, 0.122, 0.134], [1.895, 0.12, 0.132]], 10, false, false)
		"straw":
			ht.loft(hc, [[1.85, 0.27, 0.28], [1.865, 0.26, 0.27]], 12, true, true)
			ht.loft(hc, [[1.86, 0.12, 0.13], [1.955, 0.112, 0.122], [1.975, 0.085, 0.1]], 12, true, false)
			ht.loft(mat(Color(0.45, 0.12, 0.1)), [[1.862, 0.123, 0.133], [1.9, 0.12, 0.131]], 12, false, false)
		"bucket":
			ht.loft(hc, [[1.79, 0.16, 0.165], [1.83, 0.125, 0.13], [1.93, 0.108, 0.115]], 12, true, false)
		"cap", "cap_back":
			ht.loft(hc, [[1.79, 0.112, 0.12, -0.005], [1.86, 0.107, 0.113, -0.006], [1.905, 0.07, 0.08, -0.01]], 8, true, false)
			var dz := 0.16 if lk.hat == "cap" else -0.165
			ht.box(hc, Vector3(0, 1.795, dz), Vector3(0.17, 0.014, 0.11), Basis(Vector3.RIGHT, -0.12 if lk.hat == "cap" else 0.12))
		"police":
			ht.loft(hc, [[1.79, 0.113, 0.12], [1.9, 0.128, 0.135], [1.925, 0.128, 0.135]], 10, true, false)
			ht.box(black, Vector3(0, 1.79, 0.14), Vector3(0.18, 0.014, 0.08), Basis(Vector3.RIGHT, -0.2))
			ht.box(gold, Vector3(0, 1.86, 0.128), Vector3(0.04, 0.04, 0.012), Basis(Vector3.BACK, 0.785))
		"fedora":
			ht.loft(hc, [[1.83, 0.19, 0.2], [1.84, 0.19, 0.2]], 12, true, true)
			ht.loft(hc, [[1.835, 0.11, 0.12], [1.93, 0.1, 0.11], [1.955, 0.06, 0.09]], 10, true, false)
			ht.loft(mat(Color(0.5, 0.08, 0.1)), [[1.842, 0.113, 0.123], [1.87, 0.111, 0.121]], 10, false, false)
	if not ht.empty():
		var hat := _part(body, "Hat", ht)
		hat.position = Vector3(0, 1.62, 0)
		hat.scale = Vector3.ONE * 1.08
		hat.mesh = ht.commit(Vector3(0, -1.62, 0))
	# ----- arms (shoulder pivots, hanging along -y)
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "ArmL" if s < 0 else "ArmR"
		pivot.position = Vector3(s * (0.205 * w + 0.03), 1.45, 0)
		pivot.rotation.z = s * 0.07
		body.add_child(pivot)
		var a := Parts.new()
		a.loft(skin, [[0.03, 0.05, 0.053], [-0.27, 0.045, 0.048], [-0.52, 0.038, 0.04]], 8, true, false)
		match lk.sleeves:
			"short":
				a.loft(shirt, [[0.06, 0.063, 0.066], [-0.2, 0.058, 0.061]], 8, true, true)
			"long":
				var sl := shirt if top in ["suit", "uniform", "tshirt", "polo", "shirt", "hawaii"] else white
				a.loft(sl, [[0.06, 0.062, 0.065], [-0.27, 0.053, 0.056], [-0.49, 0.047, 0.05]], 8, true, true)
		a.box(skin, Vector3(0, -0.575, 0.005), Vector3(0.062, 0.1, 0.08))
		a.box(skin, Vector3(-s * 0.03, -0.55, 0.04), Vector3(0.024, 0.05, 0.03), Basis(Vector3.BACK, s * 0.3))
		_part(pivot, "Arm", a)
	# ----- legs (hip pivots)
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "LegL" if s < 0 else "LegR"
		pivot.position = Vector3(s * 0.088 * w, 0.9, 0)
		body.add_child(pivot)
		var l := Parts.new()
		l.loft(skin, [[0.0, 0.07, 0.075], [-0.42, 0.055, 0.06], [-0.84, 0.042, 0.047]], 8, false, false)
		if lk.legs == "long":
			l.loft(pants, [[0.03, 0.082, 0.088], [-0.42, 0.066, 0.07], [-0.83, 0.06, 0.064]], 8, false, true)
		else:
			l.loft(pants, [[0.03, 0.086, 0.09], [-0.36, 0.077, 0.08]], 8, false, true)
		match lk.shoes:
			"sandals", "socks":
				l.box(mat(Color(0.45, 0.3, 0.18)), Vector3(0, -0.89, 0.035), Vector3(0.1, 0.02, 0.24))
				l.box(white if lk.shoes == "socks" else skin, Vector3(0, -0.86, 0.035), Vector3(0.08, 0.045, 0.2))
				if lk.shoes == "socks":
					l.loft(white, [[-0.7, 0.047, 0.052], [-0.86, 0.045, 0.05]], 8, false, false)
				l.box(mat(Color(0.3, 0.18, 0.1)), Vector3(0, -0.855, 0.08), Vector3(0.09, 0.012, 0.03))
			_:
				var sc: Color = BLACK if lk.shoes == "boots" or top in ["suit", "dealer", "uniform", "barman"] else [Color(0.35, 0.22, 0.12), WHITE, Color(0.2, 0.3, 0.55)][int(lk.width * 100) % 3]
				l.box(mat(sc, 0.5), Vector3(0, -0.86, 0.035), Vector3(0.1, 0.08, 0.25))
				l.box(mat(Color(0.12, 0.1, 0.09)), Vector3(0, -0.895, 0.035), Vector3(0.104, 0.012, 0.254))
		_part(pivot, "Leg", l)
	body.set_meta("size", lk.height)


## A kit hat on the head, in the wearer's colour (the top hat keeps its red band).
static func _kit_hat(body: Node3D, lk: Dictionary) -> Node3D:
	var key: String = KIT_HATS[lk.hat]
	if not _hat_scenes.has(key):
		_hat_scenes[key] = load("res://assets/models/wild_west/clutter/%s.fbx" % key)
	var hat := (_hat_scenes[key] as PackedScene).instantiate() as Node3D
	hat.name = "Hat"
	hat.position = Vector3(0, KIT_HAT_Y, 0)
	hat.scale = Vector3.ONE * KIT_HAT_SCALE
	body.add_child(hat)
	var felt := mat(lk.hat_color, 0.9)
	var band := mat((lk.hat_color as Color).darkened(0.6), 0.8)
	for m in hat.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.set_surface_override_material(0, felt)
		if lk.hat != "top" and mi.mesh.get_surface_count() > 1:
			mi.set_surface_override_material(1, band)
	return hat


static func _part(parent: Node3D, name: String, p: Parts) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = p.commit()
	parent.add_child(mi)
	return mi


## Faceted multi-material mesh under construction.
class Parts:
	var surf := {}  # Material -> Array of [a, b, c, hint]

	func empty() -> bool:
		return surf.is_empty()

	func tri(m: Material, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
		if not surf.has(m):
			surf[m] = []
		surf[m].append([a, b, c, hint])

	func quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
		tri(m, a, b, c, hint)
		tri(m, a, c, d, hint)

	func box(m: Material, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var h := size / 2
		var p := []
		for i in 8:
			p.append(center + basis * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
		quad(m, p[0], p[1], p[3], p[2], basis * Vector3.FORWARD)
		quad(m, p[4], p[5], p[7], p[6], basis * Vector3.BACK)
		quad(m, p[0], p[1], p[5], p[4], basis * Vector3.DOWN)
		quad(m, p[2], p[3], p[7], p[6], basis * Vector3.UP)
		quad(m, p[0], p[2], p[6], p[4], basis * Vector3.LEFT)
		quad(m, p[1], p[3], p[7], p[5], basis * Vector3.RIGHT)

	## Stack of polygon rings around the vertical axis: [y, half width, half
	## depth, (z offset)]. Flat faces point front/back/sides.
	func loft(m: Material, rings: Array, sides := 8, cap_top := true, cap_bottom := true) -> void:
		var pts := []
		var k := 1.0 / cos(PI / sides)
		for r in rings:
			var ring := []
			var cz: float = r[3] if r.size() > 3 else 0.0
			for i in sides:
				var a := TAU * i / sides + PI / sides
				ring.append(Vector3(cos(a) * r[1] * k, r[0], sin(a) * r[2] * k + cz))
			pts.append(ring)
		for j in pts.size() - 1:
			for i in sides:
				var a: Vector3 = pts[j][i]
				var b: Vector3 = pts[j][(i + 1) % sides]
				var c: Vector3 = pts[j + 1][(i + 1) % sides]
				var d: Vector3 = pts[j + 1][i]
				var mid := (a + b + c + d) / 4
				quad(m, a, b, c, d, Vector3(mid.x, 0, mid.z - (rings[j][3] if rings[j].size() > 3 else 0.0)))
		for e in [[0, cap_bottom, Vector3.DOWN], [pts.size() - 1, cap_top, Vector3.UP]]:
			if e[1]:
				var ring: Array = pts[e[0]]
				var c := Vector3.ZERO
				for p in ring:
					c += p
				c /= sides
				for i in sides:
					tri(m, c, ring[i], ring[(i + 1) % sides], e[2])

	## Half depth (front z) of a [y, hw, hd, (cz)] ring stack at height y.
	static func ring_depth(rings: Array, y: float) -> float:
		for j in rings.size() - 1:
			var a: Array = rings[j]
			var b: Array = rings[j + 1]
			if y <= b[0]:
				var t := clampf((y - a[0]) / (b[0] - a[0]), 0.0, 1.0)
				return lerpf(a[2] + (a[3] if a.size() > 3 else 0.0), b[2] + (b[3] if b.size() > 3 else 0.0), t)
		var l: Array = rings[-1]
		return l[2]

	func commit(offset := Vector3.ZERO) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var groups := {}  # material drawn -> [[triangles, vertex colour or null], ...]
		for m in surf:
			var drawn: Material = m
			var col: Variant = null
			if NpcModel._plain.has(m):  # a plain colour: vertex colours on a shared finish
				drawn = NpcModel.finish(m)
				col = (m as StandardMaterial3D).albedo_color
			if not groups.has(drawn):
				groups[drawn] = []
			groups[drawn].append([surf[m], col])
		for drawn in groups:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for entry in groups[drawn]:
				if entry[1] != null:
					st.set_color(entry[1])
				_add_tris(st, entry[0], offset)
			st.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, drawn)
		return mesh

	func _add_tris(st: SurfaceTool, tris: Array, offset: Vector3) -> void:
		for t in tris:
			var a: Vector3 = t[0]
			var b: Vector3 = t[1]
			var c: Vector3 = t[2]
			var n := (c - a).cross(b - a)
			if n.length_squared() < 1e-12:
				continue
			n = n.normalized()
			if n.dot(t[3]) < 0.0:
				var tmp := b
				b = c
				c = tmp
				n = -n
			st.set_normal(n)
			st.add_vertex(a + offset)
			st.add_vertex(b + offset)
			st.add_vertex(c + offset)
