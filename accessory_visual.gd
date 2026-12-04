class_name AccessoryVisual
extends Resource
## A Meshy armour piece attached to an outfit: rigid on a bone, or skinned (capes).

@export var id: String = ""
@export_file("*.glb", "*.scn") var scene: String = ""
@export var bone: String = "Chest"          ## humanoid profile bone for rigid pieces
@export var offset := Transform3D.IDENTITY
@export var skinned := false
