class_name MountStance
extends SkeletonModifier3D
## A ridden mount keeps its standing stance while it runs (owner 2026-11-15: "peco peco moves his head
## when moving while riding, fix its stance to match player's position"): RO3's Peco Peco runs pitched
## far forward, head down, and its saddle sank away from the rider who sits where the standing bird's
## back is. After the animation, the pelvis, spine, neck and head take their Idle angles (the run's own
## bob of the pelvis kept, the rider follows it: `dip`), and the thighs keep the run's own direction so
## the feet still stride on the ground.

const BODY := ["Bip001 Pelvis", "Bip001 Spine", "Bip001 Neck", "Bip001 Head"]
const THIGHS := ["Bip001 L Thigh", "Bip001 R Thigh"]

var anim: AnimationPlayer
var weight := 0.0                 ## 0 the clip as it is .. 1 the standing stance (eased by the moves)
var dip := 0.0                    ## metres (world): how far the pelvis is below its standing height
var _idle := {}                   ## bone -> Quaternion (Idle, first frame)
var _idle_y := 0.0


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null or anim == null or not anim.has_animation("Idle"):
		return
	var a := anim.get_animation("Idle")
	for i in a.get_track_count():
		var path := String(a.track_get_path(i))
		var bone := path.get_slice(":", 1)
		if bone in BODY and a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			_idle[bone] = a.rotation_track_interpolate(i, 0.0)
		if bone == BODY[0] and a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			_idle_y = a.position_track_interpolate(i, 0.0).y


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or anim == null or _idle.is_empty():
		return
	var moving := String(anim.current_animation) in ["Run", "Walk"]
	weight = move_toward(weight, 1.0 if moving else 0.0, delta * 4.0)
	var pb := sk.find_bone(BODY[0])
	dip = 0.0
	if weight <= 0.001:
		return
	# the thighs' run direction, before the body above them is turned
	var keep := {}
	for t in THIGHS:
		var tb := sk.find_bone(t)
		if tb >= 0:
			keep[tb] = sk.get_bone_global_pose(tb).basis
	for b in BODY:
		var bi := sk.find_bone(b)
		if bi >= 0 and _idle.has(b):
			sk.set_bone_pose_rotation(bi, sk.get_bone_pose_rotation(bi).slerp(_idle[b], weight))
	for tb in keep:
		var g := sk.get_bone_global_pose(tb)
		sk.set_bone_global_pose(tb, Transform3D(g.basis.orthonormalized().slerp(keep[tb].orthonormalized(), weight).scaled(g.basis.get_scale()), g.origin))
	if pb >= 0:
		dip = (_idle_y - sk.get_bone_pose_position(pb).y) * weight * sk.global_transform.basis.get_scale().y
