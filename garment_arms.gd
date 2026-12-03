class_name GarmentArms
extends SkeletonModifier3D
## Wings and back garments worn: the arms don't swing back into them (owner 2026-10-26: "elbows are
## conflicting with wings when Novices run"). The thief line's run swings the upper arms nearly
## straight back (88 degrees: the elbows 11 cm behind the back, where wings sit); after the
## animation, an upper arm swung back past MAX_BACK turns forward to it, its twist kept. Other
## clips and characters without a garment keep their own swing (CharacterVisual adds this only
## while one is worn).

const MAX_BACK := 30.0       ## degrees behind straight down, in the body's side view
const SOFT_FROM := 15.0      ## the swing is squeezed smoothly from here up to MAX_BACK (no hard stop)


## The back swing kept: unchanged below SOFT_FROM, then squeezed so it never passes MAX_BACK
## (a hard stop at the limit read as a hitch in the stride, owner 2026-10-26).
static func limited(back: float) -> float:
	if back <= SOFT_FROM:
		return back
	var room := MAX_BACK - SOFT_FROM
	return SOFT_FROM + room * tanh((back - SOFT_FROM) / room)


## Clips it works on: the strides (the run it was made for) and standing. Anything else is the
## clip's own (owner 2026-11-10: "hands are glitching when double jumping, specially when wearing a
## costume garment": it measured "behind" in the model's space, so in a flip, where the body turns
## over, it kept wrenching the arms toward a "front" that was no longer the body's).
const CLIPS := ["Walk", "Run", "Idle"]

var anim: AnimationPlayer            ## the body's player (CharacterVisual sets it): which clip plays
var _w := 1.0                        ## eased 0..1: how much of the limit is on

## In the air (owner 2026-11-10: "the arms still collide with costume wings on double jump"): the
## jump, the flip and the held falling pose throw the arms up and back, through whatever is worn
## on the back. There the arms are kept in front of the garment's own front face: `back_z` is
## that face, metres along the torso's forward axis from the chest bone (CharacterVisual measures
## it on the worn model; NAN: nothing to keep clear of). Elbow first, then the hand, each eased
## toward the face and never past it. The strides keep their own limit above.
const CLEAR := 0.055         ## m kept between the garment's face and the elbow joint (an arm is ~4 cm thick)
const CLEAR_HAND := 0.075    ## the wrist: the fingers reach further
const SOFT := 0.09           ## m before the limit where the easing starts
const STRIDE_BACK := -0.1    ## walking and running: the elbows may always swing this far behind the chest
var back_z := NAN
## The body's own cape (not a worn garment): the strides keep in front of it as well (owner 2026-12-02: "fix
## elbows piercing cape when moving" (the Bard man), "fix the cape and arms from the back" (the Knight man)); a
## worn wing keeps the stride swing the owner settled (STRIDE_BACK).
var own_cape := false
var _wj := 0.0


## z kept at or in front of `least`: its own value until SOFT before it, then eased, never behind.
static func in_front(z: float, least: float) -> float:
	var from := least + SOFT
	if z >= from:
		return z
	return from - SOFT * tanh((from - z) / SOFT)


## Turns `bone` (a joint at `pivot`) so its far end `tip` sits at or in front of `least`, both in
## the torso's frame (origin `o`, basis `torso`); the length kept, the sideways direction kept.
func _swing_front(sk: Skeleton3D, bone: int, tip_bone: int, torso: Basis, o: Vector3, least: float, w: float) -> void:
	var gb := sk.get_bone_global_pose(bone)
	var d := sk.get_bone_global_pose(tip_bone).origin - gb.origin
	var l := d.length()
	if l < 0.01:
		return
	var inv := torso.inverse()
	var piv := inv * (gb.origin - o)
	var r := inv * d
	var z := in_front(piv.z + r.z, least)
	if z <= piv.z + r.z + 0.0005:
		return
	var dz := clampf(z - piv.z, -l, l)
	var side := Vector2(r.x, r.y)
	var keep := sqrt(maxf(l * l - dz * dz, 0.0))
	side = side.normalized() * keep if side.length() > 0.0001 else Vector2(0.0, -keep)
	var want := (torso * Vector3(side.x, side.y, dz)).normalized()
	var from := d / l
	if w < 1.0:
		want = from.slerp(want, w).normalized()
	sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(from, want)) * gb.basis, gb.origin))


func _arm(sk: Skeleton3D, up: String, low: String, torso: Basis, w: float) -> void:
	var u := sk.find_bone(up)
	var l := sk.find_bone(low)
	if u < 0 or l < 0:
		return
	var gu := sk.get_bone_global_pose(u)
	var d := (sk.get_bone_global_pose(l).origin - gu.origin).normalized()
	# in the torso's own frame (as it stands at rest: facing +Z, behind is -Z), wherever the body leans
	var dl := torso.inverse() * d
	var back := rad_to_deg(atan2(-dl.z, -dl.y))
	if back <= SOFT_FROM:
		return
	var side := Vector2(dl.y, dl.z).length()
	var a := deg_to_rad(limited(back))
	var want := torso * Vector3(dl.x, -cos(a) * side, -sin(a) * side).normalized()
	if w < 1.0:
		want = d.slerp(want, w).normalized()
	sk.set_bone_global_pose(u, Transform3D(Basis(Quaternion(d, want)) * gu.basis, gu.origin))


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var clip := String(anim.current_animation).get_file() if anim != null and is_instance_valid(anim) else "Run"
	_w = move_toward(_w, 1.0 if clip in CLIPS else 0.0, delta * 8.0)
	_wj = move_toward(_wj, 1.0 if clip.contains("Jump") else 0.0, delta * 8.0)
	if _w <= 0.001 and _wj <= 0.001:
		return
	# how the torso is turned from its rest: the frame "behind" is measured in
	var torso := Basis.IDENTITY
	var chest := -1
	for n in ["UpperChest", "Chest", "Spine"]:
		chest = sk.find_bone(n)
		if chest >= 0:
			torso = (sk.get_bone_global_pose(chest).basis * sk.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
			break
	if _w > 0.001:
		_arm(sk, "LeftUpperArm", "LeftLowerArm", torso, _w)
		_arm(sk, "RightUpperArm", "RightLowerArm", torso, _w)
	if chest >= 0 and not is_nan(back_z):
		# in front of the garment's face: in the air by the whole clearance; in a stride (which has
		# its own limit above, and a swing the owner settled) only what still reaches the garment
		var o := sk.get_bone_global_pose(chest).origin
		var air := _wj / maxf(_w + _wj, 0.001)
		var stride_e := back_z + CLEAR if own_cape else minf(back_z + CLEAR, STRIDE_BACK)
		var stride_h := back_z + CLEAR_HAND if own_cape else minf(back_z + CLEAR_HAND, STRIDE_BACK)
		var elbow_z := lerpf(stride_e, back_z + CLEAR, air)
		var hand_z := lerpf(stride_h, back_z + CLEAR_HAND, air)
		var w := maxf(_w, _wj)
		for side in ["Left", "Right"]:
			var up := sk.find_bone(side + "UpperArm")
			var low := sk.find_bone(side + "LowerArm")
			var hand := sk.find_bone(side + "Hand")
			if up < 0 or low < 0 or hand < 0:
				continue
			_swing_front(sk, up, low, torso, o, elbow_z, w)
			_swing_front(sk, low, hand, torso, o, hand_z, w)
