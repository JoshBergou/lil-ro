class_name CapeLegs
extends SkeletonModifier3D
## Capes and the legs (owner 2026-12-01: "run a comprehensive test on leg collision with robes / clothes / capes when
## moving / running / jumping and fix any inconsistencies"). A cape's springs feel no legs: the engine's own colliders
## left capes wedged behind the shoulders or caught on the wrong side of the body after a flip (2026-11-13), so a cape
## has only the hips' capsules, and in a jump the legs swung back through it (test `legclip`: the Crusader woman's
## greaves out through the hem of her cape, the Knight man's thigh through his).
##
## After the springs, the cape is kept behind the legs as seen from behind: wherever a bone of the cape (its middle or
## its end) lies over a thigh, a shin or a foot in that view, it is set behind that leg's back surface, however far
## the springs had let the leg through (they keep no memory of this, so a leg all the way through is caught too). The
## chain is walked from its top, each bone its own length, so the hem rides up over a heel kicked back.

const LEGS := [["LeftUpperLeg", "LeftLowerLeg"], ["LeftLowerLeg", "LeftFoot"], ["LeftFoot", "LeftToes"],
	["RightUpperLeg", "RightLowerLeg"], ["RightLowerLeg", "RightFoot"], ["RightFoot", "RightToes"]]
const SKIN := 0.03            ## m kept between the cape and a leg's surface (the cloth's thickness and then some)
const FOOT := 0.75            ## a foot's thickness, of the shin's

var chains: Array = []        ## [[bone index, ...]] top down
var end_len: Array = []       ## the last bone's length, per chain
var radii := {}               ## leg bone name -> its thickness in m (ModularCharacter.leg_radii)

var _legs: Array = []         ## [[bone a, bone b, radius]]
var _rest_need: Array = []    ## per chain, per bone: [at its middle, at its end] what `behind` asks at rest (left as modelled)
var _hips := -1
var _hips_rest_inv := Transform3D()
var _ready_for: Skeleton3D


func _setup(sk: Skeleton3D) -> void:
	_ready_for = sk
	_legs.clear()
	for l in LEGS:
		var a := sk.find_bone(l[0])
		var b := sk.find_bone(l[1])
		if a < 0 or b < 0:
			continue
		var r := float(radii.get(l[0], 0.07))
		if String(l[0]).ends_with("Foot"):
			r = float(radii.get(String(l[0]).replace("Foot", "LowerLeg"), 0.07)) * FOOT
		_legs.append([a, b, r + SKIN])
	_hips = sk.find_bone("Hips")
	if _hips >= 0:
		_hips_rest_inv = sk.get_bone_global_rest(_hips).affine_inverse()
	# what the cape already overlaps standing at rest (a cloak round the sides of the legs) stays as it was modelled
	var legs: Array = []
	for l in _legs:
		legs.append([sk.get_bone_global_rest(int(l[0])).origin, sk.get_bone_global_rest(int(l[1])).origin, float(l[2])])
	_rest_need.clear()
	for ci in chains.size():
		var ch: Array = chains[ci]
		var per: Array = []
		for ji in ch.size():
			var g := sk.get_bone_global_rest(int(ch[ji]))
			var tail := sk.get_bone_global_rest(int(ch[ji + 1])).origin if ji + 1 < ch.size() else g.origin + g.basis.y.normalized() * float(end_len[ci])
			per.append([behind(g.origin.lerp(tail, 0.5), Vector3(0, 0, -1), legs), behind(tail, Vector3(0, 0, -1), legs)])
		_rest_need.append(per)


## How far `q` must go along `back` to be behind every leg as seen from behind (0: it already is).
static func behind(q: Vector3, back: Vector3, legs: Array) -> float:
	var need := 0.0
	for leg in legs:
		var a: Vector3 = leg[0]
		var b: Vector3 = leg[1]
		var r: float = leg[2]
		# in the view from behind: everything along `back` flattened away
		var a2 := a - back * a.dot(back)
		var b2 := b - back * b.dot(back)
		var q2 := q - back * q.dot(back)
		var ab := b2 - a2
		var u := clampf((q2 - a2).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var d := q2.distance_to(a2 + ab * u)
		if d >= r:
			continue
		var surface := (a + (b - a) * u).dot(back) + sqrt(r * r - d * d)
		need = maxf(need, surface - q.dot(back))
	return need


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or chains.is_empty():
		return
	if _ready_for != sk:
		_setup(sk)
	if _legs.is_empty() or _hips < 0:
		return
	# behind the body as it stands now (the model faces +Z at rest)
	var turn := (sk.get_bone_global_pose(_hips) * _hips_rest_inv).basis
	var back := -(turn * Vector3(0, 0, 1)).normalized()
	var legs: Array = []
	for l in _legs:
		legs.append([sk.get_bone_global_pose(int(l[0])).origin, sk.get_bone_global_pose(int(l[1])).origin, float(l[2])])
	for ci in chains.size():
		var ch: Array = chains[ci]
		var n := ch.size()
		# the chain as the springs left it: its joints, and the tail of its last bone
		var poses: Array = []
		for ji in n:
			poses.append(sk.get_bone_global_pose(int(ch[ji])))
		var pts: Array = []
		for ji in n:
			pts.append((poses[ji] as Transform3D).origin)
		var last: Transform3D = poses[n - 1]
		pts.append(last.origin + last.basis.y.normalized() * float(end_len[ci]))
		# hung again from the top, every bone kept behind the legs (its middle and its end)
		var p: Vector3 = pts[0]
		var moved := false
		for ji in n:
			var a: Vector3 = pts[ji]
			var b: Vector3 = pts[ji + 1]
			var l := a.distance_to(b)
			var old_dir := (b - a).normalized() if l > 1e-5 else Vector3.DOWN
			var tail := p + old_dir * l
			var push := 0.0
			for k in 2:
				var t := 0.5 if k == 0 else 1.0
				push = maxf(push, (behind(p + (tail - p) * t, back, legs) - float(_rest_need[ci][ji][k])) / t)
			if push > 0.0005:
				tail += back * push
			if push > 0.0005 or moved:
				moved = true
				var new_dir := (tail - p).normalized()
				var tr: Transform3D = poses[ji]
				var basis := tr.basis
				if old_dir.dot(new_dir) < 0.99999 and new_dir.length() > 0.5:
					basis = Basis(Quaternion(old_dir, new_dir)) * tr.basis
				sk.set_bone_global_pose(int(ch[ji]), Transform3D(basis, p))
				p = p + new_dir * l
			else:
				p = b
