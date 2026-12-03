class_name PlayArms
extends RideArms
## An instrument played with both hands (owner 2026-11-15: "fix instrument attacks. guitars for
## instance shall be played with both hands for the arrow to shoot out"). While `playing`, the
## instrument lies across the body, its neck up to the left, and the arms reach it after the clip's
## pose: the left hand on the neck, the right hand strumming over the body. `frame` is where the
## instrument is held (skeleton space), worked out every pose; CharacterVisual puts the instrument
## there and `size` tells this how big it is (its units in skeleton units).

var playing := false
## held at the ready between songs (owner 2026-12-01: "fix the cosmic guitar fit and hand use just like how
## we did with the regular guitar"): out of a fight's swing it hung from the fist by its foot like a club; now
## whenever it is out the instrument stays across the body in both hands, the right hand still over the
## strings, and only `playing` strums
var at_ready := false
var _strum := 0.0
var size := 1.0
var frame := Transform3D()
## the left hand's grip (owner 2026-11-16: "fix their left hand so it holds instruments better, in
## the middle of the fret arm"): the middle of the neck of w_lute.glb (its body to y 0.27, the neck
## from 0.27 to 0.48, then the pegs), the neck lying along the knuckles, the palm under and behind it,
## the fingers curled round it onto the fretboard
const NECK := Vector3(0.0, 0.375, -0.006)     ## (instrument space)
const GRIP_UP := 0.85                         ## the palm faces up into the neck (the rest: back toward the body)
const STRUM := Vector3(0.0, 0.07, 0.11)       ## the right hand over the strings
const STRUM_HZ := 4.5
## the head and neck keep this share of the clip's turn from their rest while playing (owner
## 2026-11-16: "their head tilts like crazy"): a calm head over the instrument
const HEAD_KEEP := 0.3


func _init() -> void:
	influence = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	influence = move_toward(influence, 1.0 if playing or at_ready else 0.0, delta * 7.0)
	_strum = move_toward(_strum, 1.0 if playing else 0.0, delta * 5.0)
	if influence <= 0.001:
		return
	for bn in ["Neck", "Head"]:
		var b := sk.find_bone(bn)
		if b >= 0:
			var q := sk.get_bone_pose_rotation(b)
			var calm := sk.get_bone_rest(b).basis.get_rotation_quaternion().slerp(q, HEAD_KEEP)
			sk.set_bone_pose_rotation(b, q.slerp(calm, influence))
	var lu := sk.find_bone("LeftUpperArm")
	var ll := sk.find_bone("LeftLowerArm")
	var lh := sk.find_bone("LeftHand")
	var ru := sk.find_bone("RightUpperArm")
	var rl := sk.find_bone("RightLowerArm")
	var rh := sk.find_bone("RightHand")
	if lu < 0 or ll < 0 or lh < 0 or ru < 0 or rl < 0 or rh < 0:
		return
	var ls := sk.get_bone_global_pose(lu).origin
	var arm := (sk.get_bone_global_pose(ll).origin - ls).length() + (sk.get_bone_global_pose(lh).origin - sk.get_bone_global_pose(ll).origin).length()
	# model space: +Z ahead, +X the character's left. The left hand where a player holds a neck (in
	# front of the left shoulder, lower, toward the middle: sized by the arm), the instrument hung
	# from it: its neck up to the left, its face forward, its body before the belly
	var neck_dir := Vector3(0.82, 0.55, 0.1).normalized()
	var face := Vector3(0.0, 0.1, 1.0)
	face = (face - neck_dir * face.dot(neck_dir)).normalized()
	var fb := Basis(neck_dir.cross(face), neck_dir, face)
	var lt := ls + Vector3(-0.08, -0.32, 0.6) * arm
	frame = Transform3D(fb, lt - fb * (NECK * size))
	var sw := sin(Time.get_ticks_msec() / 1000.0 * TAU * STRUM_HZ) * _strum
	var rt := frame * ((STRUM + Vector3(0.05 * sw, 0.025 * sw, 0.0)) * size)
	var grip := _grip_hand(sk, lh, fb)
	if grip.is_empty():
		_reach(sk, 1.0, lu, ll, lh, lt, Vector3(0.9, -0.7, -0.2))
	else:
		# the wrist where the grip lands on the neck, then the hand turned round it and the fingers closed
		_reach(sk, 1.0, lu, ll, lh, lt - (grip.basis as Basis) * (grip.centre as Vector3), Vector3(0.9, -0.7, -0.2))
		var w := sk.get_bone_global_pose(lh).origin
		sk.set_bone_global_pose(lh, Transform3D(grip.basis, w))
	_reach(sk, -1.0, ru, rl, rh, rt, Vector3(-1.0, -0.5, -0.5))


## The left hand's frame from its rest (hand space): `along` wrist to knuckles, `palm` into the fist
## (the auto-rig's A-pose palms face down and in: ModularCharacter.set_fists), `across` index to
## little finger, `hollow` where a bar sits in the closed fist (60% to the knuckles, grip_in into the
## palm, as the katar's grip). {} without a knuckle bone.
static func fist_frame(sk: Skeleton3D, side := "Left") -> Dictionary:
	var hb := sk.find_bone(side + "Hand")
	var kb := sk.find_bone(side + "MiddleProximal")
	if hb < 0 or kb < 0:
		return {}
	var r := sk.get_bone_global_rest(hb)
	var k := sk.get_bone_global_rest(kb).origin - r.origin
	if k.length() < 1e-5:
		return {}
	var along := k.normalized()
	var palm := (Vector3.DOWN - along * Vector3.DOWN.dot(along)).normalized()
	var across := along.cross(palm).normalized()
	var inv := r.basis.inverse()
	return {"along": (inv * along).normalized(), "palm": (inv * palm).normalized(), "across": (inv * across).normalized(),
		"hollow": inv * (k * 0.6 + palm * ModularCharacter.grip_in)}


## The left hand's turn round the neck (skeleton space) and the fist's hollow (hand space):
## {"basis", "centre"}, {} without fingers. The neck runs across the closed fist, the little finger
## toward the instrument's body, the palm under the neck facing up into it, the knuckles forward:
## the fingers close over the fretboard.
func _grip_hand(sk: Skeleton3D, lh: int, fb: Basis) -> Dictionary:
	var f := fist_frame(sk)
	if f.is_empty():
		return {}
	var hand := Basis(f.along, f.palm, f.across).orthonormalized()
	var neck := fb.y.normalized()
	var under := fb.x.normalized()
	var front := fb.z.normalized()
	var across := -neck
	var palm := (-under * GRIP_UP - front * (1.0 - GRIP_UP))
	palm = (palm - across * palm.dot(across)).normalized()
	var want := Basis(palm.cross(across), palm, across).orthonormalized()     # (along x palm = across, as in rest)
	var sc := sk.get_bone_global_pose(lh).basis.get_scale()
	return {"basis": (want * hand.inverse()).orthonormalized().scaled(sc), "centre": f.hollow}
