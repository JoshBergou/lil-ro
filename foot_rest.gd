class_name FootRest
extends SkeletonModifier3D
## Feet standing as the model was made (owner 2026-12-02: "fix the feet of all male chars that have crooked feet when
## resting like assassin cross"). Every class stands on the Novice's Idle, laid on its own rig: the clip's foot turn,
## made for the Novice's foot bones, comes out on another rig's feet as toes turned in or out and soles tilted. While
## standing (CLIPS), each foot keeps its own rest pose's turn in the body's frame (as the raw model stands: flat, toes
## ahead), the ankle where the clip put it; eased in and out, so a step is the clip's own.

const CLIPS := ["Idle"]
const BONES := ["LeftFoot", "RightFoot"]

var anim: AnimationPlayer
var _w := 0.0
var _ids := PackedInt32Array()


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		for b in BONES:
			var i := sk.find_bone(b)
			if i >= 0:
				_ids.append(i)
	var clip := String(anim.current_animation).get_file() if anim != null and is_instance_valid(anim) else ""
	_w = move_toward(_w, 1.0 if clip in CLIPS else 0.0, delta * 6.0)
	if _w <= 0.001:
		return
	# the body's heading: the hips' turn from their rest about the vertical only (a lean or a bob is not the feet's)
	var hips := sk.find_bone("Hips")
	var yaw := Basis.IDENTITY
	if hips >= 0:
		var hb := sk.get_bone_global_pose(hips).basis * sk.get_bone_global_rest(hips).basis.inverse()
		var fwd := hb * Vector3(0, 0, 1)
		fwd.y = 0.0
		if fwd.length() > 0.01:
			yaw = Basis(Vector3.UP, atan2(fwd.x, fwd.z))
	for i in _ids:
		var g := sk.get_bone_global_pose(i)
		var want := (yaw * sk.get_bone_global_rest(i).basis).orthonormalized()
		var q := g.basis.orthonormalized().get_rotation_quaternion().slerp(want.get_rotation_quaternion(), _w)
		sk.set_bone_global_pose(i, Transform3D(Basis(q).scaled(g.basis.get_scale()), g.origin))
