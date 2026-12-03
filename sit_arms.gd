class_name SitArms
extends SkeletonModifier3D
## Sitting on the floor: the arms hang relaxed at the sides (the generic Sit clip held them
## out stiffly). Active only while the Sit clip plays (CharacterVisual).


func _arm(sk: Skeleton3D, side: float, up: String, low: String, hand: String) -> void:
	# model space: character faces +Z, its left is +X
	# owner: arms hang straight down beside the body, relaxed (hands resting by the hips)
	_aim(sk, sk.find_bone(up), sk.find_bone(low), Vector3(side * 0.16, -1.0, 0.06).normalized())
	_aim(sk, sk.find_bone(low), sk.find_bone(hand), Vector3(side * 0.08, -1.0, 0.18).normalized())


func _aim(sk: Skeleton3D, b: int, c: int, dir: Vector3) -> void:
	if b < 0 or c < 0:
		return
	var gb := sk.get_bone_global_pose(b)
	var cur := (sk.get_bone_global_pose(c).origin - gb.origin).normalized()
	if cur.length() < 0.5:
		return
	sk.set_bone_global_pose(b, Transform3D(Basis(Quaternion(cur, dir)) * gb.basis, gb.origin))


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_arm(sk, 1.0, "LeftUpperArm", "LeftLowerArm", "LeftHand")
	_arm(sk, -1.0, "RightUpperArm", "RightLowerArm", "RightHand")
