class_name OutfitVisual
extends Resource
## A job outfit (VRoid "outfit_body": body + clothes) for one gender, keyed by RO job.

@export var job: String = "Novice"          ## rAthena job name (JobMeta ids)
@export var job_id: int = 0                 ## RO job id (Novice 0, Swordman 1 ...)
@export_enum("M", "F") var gender: String = "M"
@export_file("*.glb", "*.scn", "*.tscn") var scene: String = ""
@export var accessories: Array[AccessoryVisual] = []   ## Meshy armour pieces attached on top
@export var default_face: String = ""       ## FaceVisual id used with this outfit
## Complete character (Meshy model: face and hair are part of the mesh): no face / hair parts.
@export var complete := false
## Transcendent ("High") version: recolour of this outfit (hue shift in turns, sat, val).
@export var trans_palette := Vector3(0.0, 1.0, 1.0)
