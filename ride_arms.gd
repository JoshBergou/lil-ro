class_name RideArms
extends SkeletonModifier3D
## Riding: the hands rest on the mount in front of the rider (owner 2026-10-25: "when using the cat
## mount, make sure player touches the mount with their hands"): after the animation, each arm
## reaches its grip (two markers on the mount, carried by the mount's own bones so they follow its
## gait) with a two-bone reach, elbows out and a little back. Player places the grips when mounting.

var grips: Array = []          ## [left Node3D, right Node3D] (global positions)
var lean := 0.0                ## radians the spine pitches forward so the hands get there
## a machine's handlebars (owner 2026-11-30: "players shall hold the motorbike's handle precisely, even if they need
## to bend their arms a bit"): the palm closes on the grip (the wrist a palm's length short of it), not the wrist
var palm := 0.0
## (owner 2026-11-14: "player shall still move arms to attack while riding a peco peco") the hands
## leave the mount while the rider fights or casts (Player keeps calling free_for) and go back after
var _free_until := 0.0
const LAP := 0.16              ## the top of the rider's thighs above the hips, in arm lengths
const WRIST := 0.85            ## how far the wrist is straightened (1 = as at rest)


func free_for(seconds: float) -> void:
	_free_until = maxf(_free_until, Time.get_ticks_msec() / 1000.0 + seconds)


func _arm(sk: Skeleton3D, side: float, up: String, low: String, hand: String, grip: Node3D) -> void:
	var u := sk.find_bone(up)
	var l := sk.find_bone(low)
	var h := sk.find_bone(hand)
	if u < 0 or l < 0 or h < 0 or grip == null or not is_instance_valid(grip):
		return
	var t := sk.global_transform.affine_inverse() * grip.global_position
	if palm > 0.0:
		var sh := sk.get_bone_global_pose(u).origin
		t += (sh - t).normalized() * palm
	_reach(sk, side, u, l, h, t, Vector3(side * 1.0, -0.6, -0.35))
	# the wrist straight, the hand going on from the forearm as it does at rest (the ride clip's own wrists,
	# made for another hold, stood bent at the end of the reach; owner 2026-11-28: "fix player's hands when
	# on all mounts")
	sk.set_bone_pose_rotation(h, sk.get_bone_pose_rotation(h).slerp(sk.get_bone_rest(h).basis.get_rotation_quaternion(), WRIST))


## A two-bone reach of arm (upper `u`, lower `l`, hand `h`) to `t` (skeleton space), the elbow
## toward `pole` (model space: the character faces +Z, its left is +X).
func _reach(sk: Skeleton3D, side: float, u: int, l: int, h: int, t: Vector3, pole: Vector3) -> void:
	var s := sk.get_bone_global_pose(u).origin
	var e := sk.get_bone_global_pose(l).origin
	var w := sk.get_bone_global_pose(h).origin
	var a := (e - s).length()
	var b := (w - e).length()
	if a < 1e-4 or b < 1e-4:
		return
	var st := t - s
	var d := clampf(st.length(), absf(a - b) + 1e-3, (a + b) * 0.985)
	var axis := st.normalized()
	t = s + axis * d
	# the elbow: on the circle round the shoulder-grip line, toward the pole (riding: out to the
	# side, down and a little back)
	pole = pole.normalized()
	var perp := (pole - axis * pole.dot(axis))
	if perp.length() < 1e-4:
		perp = Vector3(side, 0, 0)
	perp = perp.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var elbow := s + axis * x + perp * sqrt(maxf(a * a - x * x, 0.0))
	_aim(sk, u, l, (elbow - s).normalized())
	_aim(sk, l, h, (t - sk.get_bone_global_pose(l).origin).normalized())


## Turn bone `b` (global pose) so the direction to its child `c` becomes `dir`.
func _aim(sk: Skeleton3D, b: int, c: int, dir: Vector3) -> void:
	var gb := sk.get_bone_global_pose(b)
	var cur := (sk.get_bone_global_pose(c).origin - gb.origin).normalized()
	if cur.length() < 0.5 or dir.length() < 0.5:
		return
	sk.set_bone_global_pose(b, Transform3D(Basis(Quaternion(cur, dir)) * gb.basis, gb.origin))


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or grips.size() < 2:
		return
	# a quick let-go for the swing, a slower settle back onto the mount
	var want := 0.0 if Time.get_ticks_msec() / 1000.0 < _free_until else 1.0
	influence = move_toward(influence, want, delta * (10.0 if want < influence else 4.0))
	if influence <= 0.001:
		return
	var sp := sk.find_bone("Spine")
	if lean > 0.0 and sp >= 0:
		# lean over the mount: the spine pitches forward round its root (model space: +Z ahead, +X left)
		var gp := sk.get_bone_global_pose(sp)
		sk.set_bone_global_pose(sp, Transform3D(Basis(Vector3.RIGHT, lean) * gp.basis, gp.origin))
	_arm(sk, 1.0, "LeftUpperArm", "LeftLowerArm", "LeftHand", grips[0])
	_arm(sk, -1.0, "RightUpperArm", "RightLowerArm", "RightHand", grips[1])


## A mount's surface points (every third vertex, in the mount's own space), read once per model and kept: reading
## a big model's whole mesh on every summon froze the game (owner 2026-11-30: "the game is freezing for a second
## when activating mounts"; the motorbike ~85 ms). Player.prepare_mount reads them ahead, in the background warm-up.
static var _points := {}


static func mount_points(mount: Node3D) -> PackedVector3Array:
	var key := mount.scene_file_path if mount.scene_file_path != "" else str(mount.get_instance_id())
	if _points.has(key):
		return _points[key]
	var out := PackedVector3Array()
	var inv := mount.global_transform.affine_inverse()
	for mi in mount.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := inv * m.global_transform
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for i in range(0, vs.size(), 3):
				out.append(xf * vs[i])
	_points[key] = out
	return out


## Two grips on a mount's back in front of the rider: for each hand, the farthest-forward spot on
## the top of the mount's surface (its mesh as it stands; nothing higher than the shoulders: the
## cat's wings) that the arm reaches, `half` metres to its side; carried by the mount's nearest bone
## (or its root when it has none). Too far for an upright rider (a long mount, a low back), the rider
## leans: the smallest forward lean of the spine (round `pivot`, up to 25 degrees) that brings both
## hands to the mount. `frame`: the rider's hips (global), facing its +Z; `shoulders`: [left, right]
## (global); `reach`: shoulder to wrist. Returns {"grips": [left, right], "lean": radians} or {}.
static func make_grips(mount: Node3D, frame: Transform3D, shoulders: Array, pivot: Vector3, reach: float, half: float) -> Dictionary:
	var pts := PackedVector3Array()
	var mxf := mount.global_transform
	for q in mount_points(mount):
		pts.append(mxf * q)
	if pts.is_empty():
		return {}
	var inv := frame.affine_inverse()
	var loc := PackedVector3Array()
	for p in pts:
		loc.append(inv * p)
	var piv: Vector3 = inv * pivot
	# (the hands a little inside the shoulders: reins are held before the body, not at arm's width)
	half = minf(half, 0.28 * (inv * (shoulders[0] as Vector3)).distance_to(inv * (shoulders[1] as Vector3)))
	var r := maxf(half * 0.4, 0.02)
	# the top of the mount's surface by columns ahead of the rider, per side
	var tops := [{}, {}]
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		# (only the strip of the back under this hand: every point against every column took ~35 ms on a big mount)
		var band: Array = []
		for q in loc:
			if absf(q.x - side * half) < r and q.z > 0.1 * reach - r and q.z < 1.8 * reach + r:
				band.append(q)
		var zf := 0.1 * reach
		while zf < 1.8 * reach:
			var top := -INF
			for q in band:
				if absf(q.z - zf) < r and q.y > top:
					top = q.y
			if top > -INF:
				tops[k][zf] = top
			zf += 0.05 * reach
	var chosen: Array = []
	var lean := 0.0
	for step in 11:
		lean = deg_to_rad(2.5 * step)
		chosen = []
		for k in 2:
			var s: Vector3 = inv * (shoulders[k] as Vector3)
			s = piv + Basis(Vector3.RIGHT, lean) * (s - piv)
			var best := Vector3.INF
			# held like reins (owner 2026-11-28: "fix player's hands when on all mounts"; the farthest spot in
			# reach had the arms out straight, fists on a crest or a spike far ahead, in the air to the eye):
			# low before the body, half an arm's length ahead, the elbows bent; on the mount there, or on the
			# rider's own lap where the mount's back is under the thighs
			var cost_best := INF
			for zf in tops[k]:
				var y: float = float(tops[k][zf]) + 0.012
				if float(zf) < 0.55 * reach:
					y = maxf(y, LAP * reach)
				var g := Vector3((1.0 if k == 0 else -1.0) * half, y, float(zf))
				if float(zf) >= 0.18 * reach and g.y < s.y - 0.3 * reach and g.distance_to(s) <= 0.9 * reach:
					# (a hand's height over the belly's counts four times its distance from the best spot ahead:
					# a crest or a spine plate right before the saddle is not a pommel, the hands stay under it)
					var cost: float = absf(float(zf) - 0.38 * reach) + 4.0 * maxf(0.0, g.y - (s.y - 0.6 * reach))
					if cost < cost_best:
						cost_best = cost
						best = g
			# (none such: the old rule, the farthest spot of the back's surface still in reach; not what
			# rises above the shoulders there, the cat's wings)
			if best == Vector3.INF:
				for zf in tops[k]:
					var g := Vector3((1.0 if k == 0 else -1.0) * half, float(tops[k][zf]) + 0.012, float(zf))
					if g.y < s.y - 0.05 * reach and g.distance_to(s) <= 0.97 * reach and (best == Vector3.INF or g.z > best.z):
						best = g
			if best == Vector3.INF:
				break
			chosen.append(best)
		if chosen.size() == 2:
			break
	if chosen.size() < 2:
		# nothing of the mount within an arm's reach (the Dragon's and the Gladiator Chicken's backs lie far
		# under a rider's hands; the ride clip's own arms then stood out before the chest, fists closed on
		# the air): the hands rest on the rider's own lap, a little before the hips
		chosen = [Vector3(half, LAP * reach, 0.3 * reach), Vector3(-half, LAP * reach, 0.3 * reach)]
		lean = 0.0
	var out: Array = []
	var sk := mount.find_children("*", "Skeleton3D", true, false)
	var msk: Skeleton3D = sk[0] if not sk.is_empty() else null
	for best in chosen:
		var gp := frame * (best as Vector3)
		var holder: Node3D = mount
		if msk:
			var bi_best := -1
			var bd := INF
			for bi in msk.get_bone_count():
				var bp := msk.global_transform * msk.get_bone_global_pose(bi).origin
				if bp.distance_to(gp) < bd:
					bd = bp.distance_to(gp)
					bi_best = bi
			if bi_best >= 0:
				var att := BoneAttachment3D.new()
				att.bone_idx = bi_best
				msk.add_child(att)
				att.global_transform = msk.global_transform * msk.get_bone_global_pose(bi_best)
				holder = att
		var mk := Node3D.new()
		mk.name = "RideGrip"
		holder.add_child(mk)
		mk.global_position = gp
		out.append(mk)
	return {"grips": out, "lean": lean}
