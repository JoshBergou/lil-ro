class_name AttackAim
extends SkeletonModifier3D
## Melee and ammunition attacks aim at the monster's body, not the air (owner 2026-10-17): while
## a swing / shot plays, the spine bends toward the target's upper body (Monster.aim_point):
## down over a Spore, up toward a big monster, and around the clip's hit frame the arms bring the
## hands onto it (the strike lands on the mesh). Eased in and out; magic keeps its own targeting.

const BONES := [["Spine", 0.4], ["Chest", 0.35], ["UpperChest", 0.25]]
const ARMS := [["RightUpperArm", "RightHand"], ["LeftUpperArm", "LeftHand"]]
const SPINE_DOWN := deg_to_rad(55.0)
const UP_MAX := deg_to_rad(28.0)
const DOWN_GAIN := 1.6
const DEAD := deg_to_rad(12.0)   ## the clips' own swing already covers a target about chest high
const ARM_MAX := deg_to_rad(80.0)

var point := Vector3.INF      ## world-space aim point
var hold := 0.0               ## seconds left at full weight
var pitch := 0.0              ## current spine lean in radians (+ = down), for tests
var _w := 0.0
var _t := 0.0                 ## seconds since the swing started
var _hit := 0.3               ## the clip's hit moment
var _span := 0.2              ## arm aim window half-width around it


func aim(p: Vector3, seconds: float, hit_at := -1.0) -> void:
	point = p
	hold = maxf(seconds, 0.15)
	_t = 0.0
	_hit = hit_at if hit_at > 0.0 else hold * 0.45
	_span = maxf(hold * 0.35, 0.1)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	hold -= delta
	_t += delta
	_w = move_toward(_w, 1.0 if hold > 0.0 else 0.0, delta * (10.0 if hold > 0.0 else 4.0))
	if _w <= 0.001 or point == Vector3.INF:
		pitch = 0.0
		return
	var cb := sk.find_bone("UpperChest")
	if cb < 0:
		cb = sk.find_bone("Chest")
	if cb < 0:
		return
	# skeleton space (the character faces +Z, its left is +X)
	var p := sk.global_transform.affine_inverse() * point
	var d := p - sk.get_bone_global_pose(cb).origin
	var a := atan2(-d.y, maxf(Vector2(d.x, d.z).length(), 0.05))
	a = signf(a) * maxf(absf(a) - DEAD, 0.0)
	# a low target needs a real bend (a tall character over a Spore), a high one just a glance up
	pitch = clampf(a * (DOWN_GAIN if a > 0.0 else 1.0), -UP_MAX, SPINE_DOWN) * _w
	for e in BONES:
		var b := sk.find_bone(String(e[0]))
		if b < 0:
			continue
		var gp := sk.get_bone_global_pose(b)
		sk.set_bone_global_pose(b, Transform3D(Basis(Vector3.RIGHT, pitch * float(e[1])) * gp.basis, gp.origin))
	# around the hit frame the striking hands swing onto the body (pitch of shoulder -> hand
	# matched to shoulder -> target, seen from the side)
	var k := clampf(1.0 - absf(_t - _hit) / _span, 0.0, 1.0) * _w
	if k <= 0.0 or a == 0.0:
		return
	for e in ARMS:
		var ub := sk.find_bone(String(e[0]))
		var hb := sk.find_bone(String(e[1]))
		if ub < 0 or hb < 0:
			continue
		var gp := sk.get_bone_global_pose(ub)
		var dh := sk.get_bone_global_pose(hb).origin - gp.origin
		var hh := Vector3(dh.x, 0, dh.z)
		if dh.z < -0.02 or hh.length() < 0.02:     # hand behind the body (windup): leave it
			continue
		# lower / raise the hand in its own vertical plane to the target's height
		var dt := p - gp.origin
		var axis := Vector3.UP.cross(hh.normalized())
		var delta_p := clampf(atan2(-dt.y, maxf(Vector2(dt.x, dt.z).length(), 0.05)) - atan2(-dh.y, hh.length()), -ARM_MAX, ARM_MAX) * k
		sk.set_bone_global_pose(ub, Transform3D(Basis(axis, delta_p) * gp.basis, gp.origin))
