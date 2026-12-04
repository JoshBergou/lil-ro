class_name MonsterVisual
extends Resource
## Visual for a monster, keyed by RO monster id. Families share one model with recolours.

@export var mob_id: int = 0
@export var aegis: String = ""
@export_file("*.glb", "*.scn") var scene: String = ""
@export_enum("Small", "Medium", "Large") var size_class: String = "Small"
@export var height := 0.6                   ## metres (model is scaled to this on processing)
@export var family: String = ""
@export var scale_mult := 1.0   ## owner sizing on top of the size class (Fabre / Chonchon 2x)
@export var extras: PackedStringArray = []   ## attached accessories: halo, devil_horns, devil_tail
@export var fly_height := 0.0   ## metres above the ground for flyers (Chonchon...), with a gentle bob
@export var sprite_motion := false   ## a rigless model that moves as its RO sprite does (Monster._sprite_motion; MVPs always)
@export var outline := true          ## the dark line around it (off for thin cloth: the line showed through its folds)
@export var ghost := false            ## a sheet ghost as in RO: its hem ripples, it dies rising and fading (Monster)
@export var palette := Vector4(0.0, 1.0, 1.0, 0.0)   ## family recolour (hue, sat, val, enable)
@export var anim_set: String = "blob"       ## blob / humanoid / beast / own
@export var attack_hit := 0.35              ## seconds into the attack animation the hit lands
@export var attack_motion_ms := 0           ## rAthena attack motion (scales playback)
