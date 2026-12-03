class_name RideLegs
extends SkeletonModifier3D
## Riding: after the animation, the legs straddle the mount: thighs forward and out around its
## back, shins down along its flanks (the generic Ride clip keeps the knees together, so they sank
## into wide mounts). `spread` 0..1 follows the mount's width.

var spread := 0.8
## (owner 2026-11-14, arms swinging from the saddle) while the rider fights the attack clip plays, and
## its step forward and hip turn would carry the legs off the mount: the hips stay where the riding
## pose has them (Player sets `hold`), the upper body swings from there
var hold := false
var _seat := Transform3D()
var _have_seat := false


func _leg(sk: Skeleton3D, side: float, up: String, low: String) -> void:
	var u := sk.find_bone(up)
	var l := sk.find_bone(low)
	if u < 0 or l < 0:
		return
	# model space: character faces +Z, its left is +X
	var thigh := Vector3(side * (0.22 + 0.28 * spread), -0.4, 0.85).normalized()      # owner: less splayed
	var shin := Vector3(side * (0.1 + 0.15 * spread), -1.0, -0.1).normalized()
	_aim(sk, u, l, thigh)
	var foot := sk.find_bone(low.replace("LowerLeg", "Foot"))
	_aim(sk, l, foot, shin)


## Turn bone `b` (global pose) so the direction to its child `c` becomes `dir`.
func _aim(sk: Skeleton3D, b: int, c: int, dir: Vector3) -> void:
	if b < 0 or c < 0:
		return
	var gb := sk.get_bone_global_pose(b)
	var gc := sk.get_bone_global_pose(c)
	var cur := (gc.origin - gb.origin).normalized()
	if cur.length() < 0.5:
		return
	var q := Quaternion(cur, dir)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * gb.basis, gb.origin))


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var hb := sk.find_bone("Hips")
	if hb >= 0:
		if hold and _have_seat:
			sk.set_bone_global_pose(hb, _seat)
		elif not hold:
			_seat = sk.get_bone_global_pose(hb)
			_have_seat = true
	_leg(sk, 1.0, "LeftUpperLeg", "LeftLowerLeg")
	_leg(sk, -1.0, "RightUpperLeg", "RightLowerLeg")
