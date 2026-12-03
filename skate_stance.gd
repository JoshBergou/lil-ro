class_name SkateStance
extends SkeletonModifier3D
## On a skateboard (owner 2026-11-20: "give player a skateboarder stance when riding it"): after the standing
## animation the body turns side-on to the board, left foot in front, feet apart along the deck, knees bent,
## the head and shoulders turned back the way it rolls and the arms out a little for balance. `crouch` 0..1 is
## deeper while it rolls. While the rider fights (`hold`) the body squares up to the target again and only the
## bent knees stay.
## Both feet stay ON the deck (owner 2026-11-20: "fix player stance over the skateboard where both feet stay on
## it"): with a `board` (SkateStance.stand_on) each foot is pinned to its own spot on the deck, the leading one
## over the front wheels and the other over the rear ones, by a two-bone leg solve; the hips stand centred over
## the board. The spots are the board's: when it tips or comes up under the rider (the ollie), the feet go with
## it and the knees fold.

const YAW := -1.15            ## rad: the body's front swings to the rider's right, the left side leads
var hold := false
var crouch := 0.0
var _w := 1.0                  # 1 = side-on, 0 = squared up to fight
var _c := 0.0
var _deck_rest_y := 0.0        # the deck's top in the skeleton's frame while the board lies flat under the rider
var last := {}                 ## the feet and their spots as last posed (tests)
var board: Node3D              ## the skateboard (its frame carries the feet)
var deck := Vector3.ZERO       ## the middle of the deck's top between the axles, in the board's frame
var axle_half := 0.3           ## half the distance between the axles, in the board's frame
## a kickflip (Player._kick_step): the board's roll about its length, which the feet don't follow, and how far
## the feet are off the deck (in the board's frame)
var flip_roll := 0.0
var feet_lift := 0.0
const STANCE := 0.33           ## each foot this share of a leg's length from the middle (never past the axles)
const REACH := 0.94            ## how straight the legs stand (share of their length), standing ...
const REACH_ROLL := 0.86       ## ... and rolling
const HEEL := 0.4              ## the foot lies across the deck: the ankle this share of the foot behind its middle


## Pins `stance`'s feet to `mount`'s deck: `seat_y` = the deck's top over the mount's origin (m, world).
static func stand_on(stance: SkateStance, mount: Node3D, seat_y: float) -> void:
	if stance == null or mount == null:
		return
	var inv := mount.global_transform.affine_inverse()
	var zs: Array = []
	for w in mount.find_children("wheel_*", "Node3D", true, false):
		zs.append((inv * (w as Node3D).global_position).z)
	stance.board = mount
	var mid := 0.0
	if zs.size() >= 2:
		mid = (float(zs.max()) + float(zs.min())) * 0.5
		stance.axle_half = (float(zs.max()) - float(zs.min())) * 0.5
	stance.deck = Vector3(0.0, seat_y / maxf(mount.scale.y, 0.001), mid)


## Two-bone leg: the foot's ankle to `target`, the knee toward `pole`, the toes along `toe_dir`.
func _leg(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3, toe_dir: Vector3) -> void:
	var u := sk.find_bone(side + "UpperLeg")
	var l := sk.find_bone(side + "LowerLeg")
	var f := sk.find_bone(side + "Foot")
	if u < 0 or l < 0 or f < 0:
		return
	var root := sk.get_bone_global_pose(u).origin
	var knee0 := sk.get_bone_global_pose(l).origin
	var a := root.distance_to(knee0)
	var b := knee0.distance_to(sk.get_bone_global_pose(f).origin)
	var to := target - root
	if to.length() < 0.001:
		return
	var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var along := to.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var perp := pole - along * pole.dot(along)
	perp = perp.normalized() if perp.length() > 0.001 else Vector3.FORWARD
	var knee := root + along * x + perp * h
	_aim(sk, u, l, knee - root)
	_aim(sk, l, f, root + along * d - knee)
	var t := sk.find_bone(side + "Toes")
	if t >= 0 and toe_dir.length() > 0.001:
		_aim(sk, f, t, toe_dir)


## Feet on the deck: false when there is no board to stand on (the caller poses the legs freely).
func _legs_on_deck(sk: Skeleton3D, hb: int, turn: Basis, toes: Dictionary, ankles: Dictionary) -> bool:
	if board == null or not is_instance_valid(board) or not board.is_inside_tree():
		return false
	var bxf := board.global_transform
	if flip_roll != 0.0 or feet_lift != 0.0:
		# a kickflip: the feet keep to the deck as it was before it spun, popped a little off it
		bxf = (bxf * Transform3D(Basis(Vector3(0, 0, 1), -flip_roll), Vector3.ZERO)).translated_local(Vector3(0, feet_lift, 0))
	var bt := sk.global_transform.affine_inverse() * bxf      # the board in the skeleton's frame
	var n := bt.basis.y.normalized()
	var front := turn * Vector3(0, 0, 1)
	var along := turn * Vector3(1, 0, 0)          # the body's left: up the board when side-on
	var tilt := Basis(Quaternion(Vector3.UP, n)) if n.dot(Vector3.UP) < 0.9999 else Basis.IDENTITY
	var lu := sk.find_bone("LeftUpperLeg")
	var ll := sk.find_bone("LeftLowerLeg")
	var lf := sk.find_bone("LeftFoot")
	var ru := sk.find_bone("RightUpperLeg")
	if lu < 0 or ll < 0 or ru < 0:
		return false
	var leg := sk.get_bone_global_pose(lu).origin.distance_to(sk.get_bone_global_pose(ll).origin) \
			+ sk.get_bone_global_pose(ll).origin.distance_to(sk.get_bone_global_pose(lf).origin)
	var zs := maxf(bt.basis.z.length(), 0.001)
	var half := minf(axle_half * 0.92, STANCE * leg / zs) * _w + minf(axle_half * 0.92, 0.22 * leg / zs) * (1.0 - _w)
	var spots := {"Left": bt * (deck + Vector3(0, 0, half)), "Right": bt * (deck - Vector3(0, 0, half))}
	var want := {}
	var toe := {}
	for side in ["Left", "Right"]:
		var tv: Vector3 = toes.get(side, front * 0.15)
		var across := Vector3(tv.x, 0.0, tv.z)
		toe[side] = tilt * tv
		# the foot lies across the deck, its middle on the spot; the ankle stands its own height over the sole
		want[side] = (spots[side] as Vector3) - tilt * across * HEEL + n * float(ankles.get(side, 0.08))
	# the hips: centred over the two spots, as high as the bent legs reach from the deck at rest (when the
	# board comes up under them, in a jump, they stay and the knees fold)
	var hg := sk.get_bone_global_pose(hb)
	var mid: Vector3 = ((want.Left as Vector3) + (want.Right as Vector3)) * 0.5
	sk.set_bone_global_pose(hb, Transform3D(hg.basis, Vector3(mid.x, hg.origin.y, mid.z)))
	var k := lerpf(REACH, REACH_ROLL, _c)
	var uy := INF
	for e in [[lu, "Left"], [ru, "Right"]]:
		var r := sk.get_bone_global_pose(int(e[0])).origin
		var w: Vector3 = want[e[1]]
		var dh := Vector2(w.x - r.x, w.z - r.z).length()
		var top := float(ankles.get(e[1], 0.08)) + _deck_rest_y + sqrt(maxf(k * k * leg * leg - dh * dh, 0.09 * leg * leg))
		uy = minf(uy, top - (r.y - sk.get_bone_global_pose(hb).origin.y))
	hg = sk.get_bone_global_pose(hb)
	sk.set_bone_global_pose(hb, Transform3D(hg.basis, Vector3(hg.origin.x, uy, hg.origin.z)))
	_leg(sk, "Left", want.Left, front + along * 0.45, toe.Left)
	_leg(sk, "Right", want.Right, front - along * 0.45, toe.Right)
	# (tests: a modifier's pose can't be read from outside its pass) where the ankles and their spots are, world
	var g := sk.global_transform
	last = {"left": g * sk.get_bone_global_pose(lf).origin, "right": g * sk.get_bone_global_pose(sk.find_bone("RightFoot")).origin,
		"left_want": g * (want.Left as Vector3), "right_want": g * (want.Right as Vector3),
		"left_spot": g * (spots.Left as Vector3), "right_spot": g * (spots.Right as Vector3),
		"hips": g * sk.get_bone_global_pose(hb).origin}
	return true


func _aim(sk: Skeleton3D, b: int, c: int, dir: Vector3) -> void:
	if b < 0 or c < 0:
		return
	var gb := sk.get_bone_global_pose(b)
	var cur := (sk.get_bone_global_pose(c).origin - gb.origin).normalized()
	if cur.length() < 0.5:
		return
	sk.set_bone_global_pose(b, Transform3D(Basis(Quaternion(cur, dir.normalized())) * gb.basis, gb.origin))


func _turn(sk: Skeleton3D, bone: String, a: float) -> void:
	var b := sk.find_bone(bone)
	if b < 0:
		return
	var g := sk.get_bone_global_pose(b)
	sk.set_bone_global_pose(b, Transform3D(Basis(Vector3.UP, a) * g.basis, g.origin))


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var hb := sk.find_bone("Hips")
	var lf := sk.find_bone("LeftFoot")
	var rf := sk.find_bone("RightFoot")
	if hb < 0 or lf < 0 or rf < 0:
		return
	_w = move_toward(_w, 0.0 if hold else 1.0, delta * 6.0)
	_c = move_toward(_c, crouch, delta * 3.0)
	var yaw := YAW * _w
	var turn := Basis(Vector3.UP, yaw)
	var feet0 := (sk.get_bone_global_pose(lf).origin.y + sk.get_bone_global_pose(rf).origin.y) * 0.5
	var toes := {}
	var ankles := {}
	for side in ["Left", "Right"]:
		var f := sk.find_bone(side + "Foot")
		var t := sk.find_bone(side + "Toes")
		ankles[side] = clampf(sk.get_bone_global_pose(f).origin.y, 0.03, 0.2)     # the ankle over the sole (the clip stands on y = 0)
		if t >= 0:
			toes[side] = turn * (sk.get_bone_global_pose(t).origin - sk.get_bone_global_pose(f).origin)
	# the whole body side-on, about the hips' own upright
	var hg := sk.get_bone_global_pose(hb)
	sk.set_bone_global_pose(hb, Transform3D(turn * hg.basis, hg.origin))
	# ...the shoulders half way back, the head all the way: it looks where the board goes
	_turn(sk, "Spine", -yaw * 0.14)
	_turn(sk, "Chest", -yaw * 0.14)
	_turn(sk, "Neck", -yaw * 0.3)
	_turn(sk, "Head", -yaw * 0.32)
	# arms out for balance: the leading one ahead, the other behind
	if _w > 0.01:
		var down := Vector3.DOWN
		for arm in [["LeftUpperArm", "LeftLowerArm", 1.0], ["RightUpperArm", "RightLowerArm", -1.0]]:
			var u := sk.find_bone(arm[0])
			var l := sk.find_bone(arm[1])
			if u < 0 or l < 0:
				continue
			var cur := (sk.get_bone_global_pose(l).origin - sk.get_bone_global_pose(u).origin).normalized()
			var want := (down * 0.8 + Vector3(0, 0, float(arm[2])) * (0.55 + 0.15 * _c) + turn * Vector3(0, 0, 0.12)).normalized()
			_aim(sk, u, l, cur.slerp(want, _w))
	if _legs_on_deck(sk, hb, turn, toes, ankles):
		return
	# no board to stand on: feet apart along the deck, knees forward of the body
	var front := turn * Vector3(0, 0, 1)
	var along := turn * Vector3(1, 0, 0)          # the body's left: up the board when side-on
	var bend := 0.42 + 0.22 * _c
	for leg in [["Left", 1.0], ["Right", -1.0]]:
		var side: String = leg[0]
		var s: float = leg[1]
		var u := sk.find_bone(side + "UpperLeg")
		var l := sk.find_bone(side + "LowerLeg")
		var f := sk.find_bone(side + "Foot")
		_aim(sk, u, l, Vector3.DOWN * 0.8 + along * s * 0.3 + front * bend)
		_aim(sk, l, f, Vector3.DOWN * 0.9 + along * s * 0.15 - front * (bend - 0.05))
		if toes.has(side):
			_aim(sk, f, sk.find_bone(side + "Toes"), toes[side])
	# the bent legs are shorter: the hips come down until the feet are back on the deck
	var feet1 := (sk.get_bone_global_pose(lf).origin.y + sk.get_bone_global_pose(rf).origin.y) * 0.5
	hg = sk.get_bone_global_pose(hb)
	sk.set_bone_global_pose(hb, Transform3D(hg.basis, hg.origin + Vector3(0, feet0 - feet1, 0)))
