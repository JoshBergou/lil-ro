class_name CloakArms
extends SkeletonModifier3D
## Arms worn under a cloak keep still (owner 2026-11-28: "fix the male wizard's hands and cape behavior").
## The male Wizard's arms hang inside his cloak, each a single bone from shoulder to fist (cloak_arms.py: the
## auto-rig had taken the cloak's sides for his forearms), and parts of the cloak lie on them. The strides swing
## the upper arms forty degrees and more: the fists came out through the cloak at every step and the cloth on
## the arms tore a hole in its back. On a body with a "<model>.glb.cloak" file beside it, standing and on the
## move, the arm bones keep to their rest but for a fifth of the clip's swing: the hands stay at the hips,
## under the cloak, and the cloak hangs and flows whole on its own chains (ModularCharacter.springs).
## Other clips (a cast, a hit) are the clip's own: there the arms come out, as they should.

const CLIPS := ["Walk", "Run", "Idle", "Sit"]
const KEEP := 0.2            ## how much of the clip's swing stays
const BONES := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]

var anim: AnimationPlayer
var _w := 1.0
var _ids := PackedInt32Array()


## Whether a body is one of these (its model's own marker file, written by art/pipeline/cloak_arms.py).
static func wanted(scene_path: String) -> bool:
	return FileAccess.file_exists(scene_path + ".cloak")


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		for b in BONES:
			var i := sk.find_bone(b)
			if i >= 0:
				_ids.append(i)
	var clip := String(anim.assigned_animation) if anim != null else "Idle"
	var on := clip in CLIPS
	_w = move_toward(_w, 1.0 if on else 0.0, get_process_delta_time() * 6.0)
	if _w <= 0.001:
		return
	for i in _ids:
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var now := sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, now.slerp(rest, (1.0 - KEEP) * _w))
