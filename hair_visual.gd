class_name HairVisual
extends Resource
## A hairstyle (RO hairstyle number) for one gender. Authored light grey-beige; dyed in shader.

@export var style: int = 1                  ## RO hairstyle id
@export_enum("M", "F") var gender: String = "M"
@export_file("*.glb", "*.scn") var scene: String = ""
@export_range(0, 2) var headgear_clearance := 0   ## 0 normal, 1 bulky (hats hide more of it)
@export_range(0.05, 1.0) var brightness := 0.6     ## average brightness of the hair texture (dye reference)
