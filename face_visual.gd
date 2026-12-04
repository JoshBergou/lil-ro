class_name FaceVisual
extends Resource
## A VRoid face part (head skin, eyes, brows, mouth) for one gender.

@export var id: String = "face_01_m"
@export_enum("M", "F") var gender: String = "M"
@export_file("*.glb", "*.scn") var scene: String = ""
