extends SceneTree
func _init():
	await process_frame
	var cv := CharacterVisual.new()
	root.add_child(cv)
	cv.apply({"job": "Novice", "gender": "F", "hair_style": 3, "hair_color": 4, "equipment": {}})
	await process_frame
	await process_frame
	for mi in cv.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		print("MI ", mi.name, " ", ab.get_center(), " ", ab.size)
	var sk: Skeleton3D = cv.skeleton
	print("SKEL xf ", sk.global_transform)
	print("HEAD ", sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin)
	quit()
