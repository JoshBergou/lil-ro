class_name LegCloth
extends SkeletonModifier3D
## Cloth that hangs from the hips moves with the legs (owner 2026-11-28: "fix all leg movement that collides
## with sashes or robes, based on how it works on the male acolyte's legs"). The Acolyte man's coat is skinned to
## his legs as the auto-rig left it: each side of it goes with the leg under it, and no knee comes through.
## The bodies whose tabards, sashes, coat tails and skirts were put on bones of their own (cape_bones.py,
## "skirt" chains) swung them as springs instead, blind to the legs: a knee came out through a priest's coat
## at every stride.
##
## Here those chains are not springs. Every joint of a chain is carried by the hips and the leg bones near
## it, by its distance to each in the rest pose (what skin weights would have done), so a panel over a thigh
## rides that thigh and one between the legs stays between them. Then no point of a chain is left inside a
## leg: it is set out on the leg's surface, the way it was already leaning, and the chain below hangs on from
## there, its bones their own length.

const DRIVERS := ["Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]
const ENDS := ["", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]       ## where each driver's bone ends
const NEAR := 0.03            ## m added to every distance: no bone owns a joint outright
const FOLLOW := 0.9           ## how much of the legs' carrying a joint takes (the rest: the hips alone)
## Tests: LEG_CLOTH_OLD=1 hangs the cloth as before 2026-12-01 (tails only, no feet, no view from the side).
static var OLD := OS.get_environment("LEG_CLOTH_OLD") == "1"
const SKIN := 0.022           ## m a chain is kept off a leg's own surface (the cloth's thickness and then some)
## How big the character stands on the screen decides how much of this runs (owner 2026-12-01: "central prontera
## is running at 60 fps": 25 townsfolk wearing this cloth, 1084 chain bones, took ~9 ms of every frame): taller than
## FULL_PX its legs are kept out of the cloth; down to CARRY_PX the cloth only rides the legs; smaller, or off the
## screen, it hangs as modelled (nobody makes out a hem at that size). LEG_CLOTH_LOD=0: always the whole of it (tests).
const FULL_PX := 160.0
const CARRY_PX := 60.0
static var LOD_OFF := OS.get_environment("LEG_CLOTH_LOD") == "0"
## (test: LEG_CLOTH_NOPUSH=1 carries the cloth but never sets it out of the legs)
static var NO_PUSH := OS.get_environment("LEG_CLOTH_NOPUSH") == "1"


## The character's height on the screen in pixels (0: off the screen), as this camera sees the skeleton.
static func screen_px(sk: Skeleton3D, cam: Camera3D) -> float:
	var h := 1.65 * sk.global_basis.get_scale().y
	var foot := sk.global_position
	var top := foot + Vector3.UP * h
	if not (cam.is_position_in_frustum(foot) or cam.is_position_in_frustum(top) or cam.is_position_in_frustum(foot.lerp(top, 0.5))):
		return 0.0
	var vh := float(sk.get_viewport().get_visible_rect().size.y)
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return vh * h / maxf(cam.size, 0.01)
	var d := maxf(cam.global_position.distance_to(foot.lerp(top, 0.5)), 0.1)
	return vh * h / (2.0 * d * tan(deg_to_rad(cam.fov) * 0.5))

## How much of the legs' carrying a joint takes, for this body: a springs file's "leg_follow" (owner 2026-12-02: "their
## design shall look like the raw mesh": carried 90 % by the legs, the Priest's, Summoner's, Sage's robes flared out with
## the standing pose's legs; low, the cloth keeps its modelled shape on the hips and the legs only set it out of their way)
var follow := FOLLOW
## Standing still the legs set nothing out (owner 2026-12-02: "their design shall look like the raw mesh": the standing
## pose's legs, apart from the T-pose's, pushed the Priest's, Alchemist's, Summoner's robes out into bells); on the move
## (any other clip: walks, runs, attacks, sitting) they do, eased in and out. CharacterVisual hands the player over.
const STILL := ["Idle"]
## ...and on the move the legs carry the cloth this much (a springs file's "leg_follow_move"): held on the hips at a run,
## a heel kicked back came out through the Priest's and the Mage's coats; swinging with the strides it stays round them
const FOLLOW_MOVE := 0.9      ## (as before 2026-12-02 on the move: at 0.6 a heel still came through)
var follow_move := FOLLOW_MOVE
## ...and whether the legs set this body's chains out of their way (a springs file's "leg_push": false: carried
## only; owner 2026-12-02, the Acolyte woman's dress folded over between chains set out by the legs and showed its
## inside in grey patches; the body shader's leg push keeps the legs inside it instead)
var leg_push := true
var anim: AnimationPlayer
var _pw := 1.0
var _pw_t := -1.0
var chains: Array = []        ## [[bone index, ...]] from the waist down
var end_len: Array = []       ## the last bone's length, per chain
var caps: Array = []          ## [{"a": bone, "b": bone, "radius": m}] the legs, as the body's springs file has them

var _ready_for: Skeleton3D
var _drv := PackedInt32Array()
var _drv_rest_inv: Array = []
var _rest: Array = []         ## per chain, per joint: its rest in the skeleton's space
var _w: Array = []            ## per chain, per joint: PackedFloat32Array over DRIVERS
var _len: Array = []          ## per chain, per joint: its bone's length
var _out: Array = []          ## per chain: the side of the body it hangs on, at rest (level, from the hips)
var _rest_need: Array = []    ## per chain, per bone: [middle, end] how far in a leg it already sits at rest, seen from its side


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _setup(sk: Skeleton3D) -> void:
	_ready_for = sk
	_drv.clear()
	_drv_rest_inv.clear()
	_rest.clear()
	_w.clear()
	_len.clear()
	var seg: Array = []
	for k in DRIVERS.size():
		var b := sk.find_bone(DRIVERS[k])
		_drv.append(b)
		if b < 0:
			_drv_rest_inv.append(Transform3D())
			seg.append([Vector3.ZERO, Vector3.ZERO])
			continue
		var r := sk.get_bone_global_rest(b)
		_drv_rest_inv.append(r.affine_inverse())
		var e := sk.find_bone(ENDS[k]) if ENDS[k] != "" else -1
		var end_p := sk.get_bone_global_rest(e).origin if e >= 0 else r.origin
		if k == 0:
			# the hips: from their joint down to between the two thigh joints
			var l := sk.find_bone("LeftUpperLeg")
			var rr := sk.find_bone("RightUpperLeg")
			if l >= 0 and rr >= 0:
				end_p = (sk.get_bone_global_rest(l).origin + sk.get_bone_global_rest(rr).origin) * 0.5
		seg.append([r.origin, end_p])
	for ci in chains.size():
		var ch: Array = chains[ci]
		var rests: Array = []
		var ws: Array = []
		var lens := PackedFloat32Array()
		for ji in ch.size():
			var g := sk.get_bone_global_rest(int(ch[ji]))
			rests.append(g)
			var tail := sk.get_bone_global_rest(int(ch[ji + 1])).origin if ji + 1 < ch.size() else g.origin + (g.basis.y.normalized() * float(end_len[ci]))
			if ji + 1 >= ch.size() and ji > 0:
				# (the last bone runs on the way the chain was going, not along an axis of its own)
				var prev := sk.get_bone_global_rest(int(ch[ji - 1])).origin
				tail = g.origin + (g.origin - prev).normalized() * float(end_len[ci])
			lens.append(g.origin.distance_to(tail))
			var mid := (g.origin + tail) * 0.5
			var w := PackedFloat32Array()
			var total := 0.0
			for k in DRIVERS.size():
				var x := 0.0
				if _drv[k] >= 0:
					var d := _seg_dist(mid, seg[k][0], seg[k][1])
					x = 1.0 / ((d + NEAR) * (d + NEAR))
				w.append(x)
				total += x
			for k in w.size():
				w[k] = w[k] / maxf(total, 1e-9)
			ws.append(w)
		_rest.append(rests)
		_w.append(ws)
		_len.append(lens)
	# each chain's side of the body (from the hips, level), and how much a leg already overlaps it there at rest
	_out.clear()
	_rest_need.clear()
	var hips_rest := sk.get_bone_global_rest(_drv[0]).origin if _drv[0] >= 0 else Vector3.ZERO
	var rest_legs := _legs_at(sk, true)
	for ci in chains.size():
		var root: Vector3 = (_rest[ci][0] as Transform3D).origin
		var out := Vector3(root.x - hips_rest.x, 0.0, root.z - hips_rest.z)
		out = out.normalized() if out.length() > 0.01 else Vector3(0, 0, 1)
		_out.append(out)
		var per: Array = []
		var ch: Array = chains[ci]
		for ji in ch.size():
			var a: Vector3 = (_rest[ci][ji] as Transform3D).origin
			var b: Vector3 = (_rest[ci][ji + 1] as Transform3D).origin if ji + 1 < ch.size() else a + ((a - (_rest[ci][ji - 1] as Transform3D).origin).normalized() if ji > 0 else Vector3.DOWN) * float(_len[ci][ji])
			per.append([CapeLegs.behind(a.lerp(b, 0.5), out, rest_legs), CapeLegs.behind(b, out, rest_legs)])
		_rest_need.append(per)


## The legs as capsules [a, b, radius + SKIN]: thighs and shins from the springs file's colliders, and below each shin its
## foot, three quarters as thick (a long robe's hem met the toes in a stride). At rest or as posed now.
func _legs_at(sk: Skeleton3D, rest: bool, feet := true) -> Array:
	var legs: Array = []
	for c in caps:
		var an := String(c.get("a", ""))
		var a := sk.find_bone(an)
		var b := sk.find_bone(String(c.get("b", "")))
		if a < 0 or b < 0 or not an.contains("Leg"):
			continue
		var r := float(c.get("radius", 0.05))
		legs.append([_at(sk, a, rest), _at(sk, b, rest), r + SKIN])
		var side := an.trim_suffix("LowerLeg")
		if side != an and feet and not OLD:
			var f := sk.find_bone(side + "Foot")
			var t := sk.find_bone(side + "Toes")
			if f >= 0 and t >= 0:
				legs.append([_at(sk, f, rest), _at(sk, t, rest), r * 0.75 + SKIN])
	return legs


static func _at(sk: Skeleton3D, b: int, rest: bool) -> Vector3:
	return sk.get_bone_global_rest(b).origin if rest else sk.get_bone_global_pose(b).origin


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or chains.is_empty():
		return
	if _ready_for != sk:
		_setup(sk)
	# how far each carrying bone has gone from its rest
	var delta: Array = []
	for k in _drv.size():
		delta.append(sk.get_bone_global_pose(_drv[k]) * (_drv_rest_inv[k] as Transform3D) if _drv[k] >= 0 else Transform3D())
	# the legs as they stand now (far from the camera only the thighs and shins, and only from inside: nobody sees it)
	var cam := sk.get_viewport().get_camera_3d() if sk.is_inside_tree() else null
	var px := FULL_PX
	if cam != null and not LOD_OFF:
		px = screen_px(sk, cam)
		if px < CARRY_PX:
			return
	var full := not OLD and px >= FULL_PX and (cam == null or cam.global_position.distance_to(sk.global_position) < ModularCharacter.CLOTH_FAR)
	# (between the two sizes: carried by the legs only, no leg tested)
	var legs := _legs_at(sk, false, full) if px >= FULL_PX and not NO_PUSH and leg_push else []
	if NO_PUSH or not leg_push:
		full = false
	var hips_fwd := (delta[0] as Transform3D).basis.z.normalized()
	# (how much the legs set the cloth out: none standing still, all of it on the move)
	var clip := String(anim.current_animation).get_file() if anim != null and is_instance_valid(anim) else ""
	var now_t := Time.get_ticks_msec() / 1000.0
	var dt := clampf(now_t - _pw_t, 0.0, 0.1) if _pw_t >= 0.0 else 0.0
	_pw_t = now_t
	_pw = move_toward(_pw, 0.0 if clip in STILL else 1.0, dt * 4.0) if dt > 0.0 else (0.0 if clip in STILL else 1.0)
	var pw := _pw
	var fol := lerpf(follow, maxf(follow, follow_move), pw)
	for ci in chains.size():
		var ch: Array = chains[ci]
		var n := ch.size()
		# carried: each joint where its bones take it
		var carried: Array = []
		for ji in n:
			var rest: Transform3D = _rest[ci][ji]
			var w: PackedFloat32Array = _w[ci][ji]
			var by_hips: Transform3D = (delta[0] as Transform3D) * rest
			var o := Vector3.ZERO
			var q := Quaternion(0, 0, 0, 0)
			var q0 := by_hips.basis.get_rotation_quaternion()
			for k in _drv.size():
				if w[k] <= 0.0005:
					continue
				var t: Transform3D = (delta[k] as Transform3D) * rest
				o += t.origin * w[k]
				var qk := t.basis.get_rotation_quaternion()
				if qk.dot(q0) < 0.0:
					qk = -qk
				q = Quaternion(q.x + qk.x * w[k], q.y + qk.y * w[k], q.z + qk.z * w[k], q.w + qk.w * w[k])
			q = q.normalized() if q.length_squared() > 1e-9 else q0
			carried.append(Transform3D(Basis(q0.slerp(q, fol)), by_hips.origin.lerp(o, fol)))
		# hung: from the first joint down, no point inside a leg, every bone its own length
		var p: Vector3 = (carried[0] as Transform3D).origin
		for ji in n:
			var t: Transform3D = carried[ji]
			var l: float = _len[ci][ji]
			var want_tail: Vector3 = (carried[ji + 1] as Transform3D).origin if ji + 1 < n else t.origin + (t.origin - (carried[ji - 1] as Transform3D).origin).normalized() * l if ji > 0 else t.origin + t.basis.y.normalized() * l
			var old_dir := (want_tail - t.origin).normalized()
			var tail := p + old_dir * l
			# (the bone's middle first: a knee came through a panel between two of its joints, test `legclip`)
			for leg in (legs if full else []):
				var la: Vector3 = leg[0]
				var lb: Vector3 = leg[1]
				var mid := p + (tail - p) * 0.5
				var ab := lb - la
				var u := clampf((mid - la).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
				var v := mid - (la + ab * u)
				var r: float = leg[2]
				if v.length() < r:
					tail += (v.normalized() if v.length() > 1e-4 else hips_fwd) * (r - v.length()) * 2.0 * pw
			for leg in legs:
				var a: Vector3 = leg[0]
				var b: Vector3 = leg[1]
				var ab := b - a
				var u := clampf((tail - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
				var c := a + ab * u
				var v := tail - c
				var r: float = leg[2]
				if v.length() < r:
					tail = tail.lerp(c + (v.normalized() if v.length() > 1e-4 else hips_fwd) * r, pw)
			# seen from the chain's own side of the body, it stays outside every leg (a calf kicked back went through the
			# Priest man's coat between two chains, which a push from inside a leg never reached; test `legclip`).
			# What it overlapped at rest stays as modelled.
			var out_now := ((delta[0] as Transform3D).basis * (_out[ci] as Vector3)).normalized()
			var push := 0.0
			for k in (2 if full else 0):
				var tt := 0.5 if k == 0 else 1.0
				push = maxf(push, (CapeLegs.behind(p + (tail - p) * tt, out_now, legs) - float(_rest_need[ci][ji][k])) / tt)
			if push > 0.0005 and full:
				tail += out_now * push * pw
			var new_dir := (tail - p).normalized()
			var basis := t.basis
			if old_dir.dot(new_dir) < 0.99999 and new_dir.length() > 0.5:
				basis = Basis(Quaternion(old_dir, new_dir)) * t.basis
			sk.set_bone_global_pose(int(ch[ji]), Transform3D(basis.orthonormalized(), p))
			p = p + new_dir * l
