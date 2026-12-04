class_name EquipVisual
extends Resource
## Visual for a piece of equipment, keyed by RO item id and view id (what rAthena sends).

@export var item_id: int = 0
@export var view_id: int = 0
@export var aegis: String = ""
## head_top, head_mid, head_low (multi-slot headgear lists several), garment, weapon, shield
@export var slots: PackedStringArray = []
@export var weapon_type: String = ""        ## rAthena subtype (Dagger, 1hSword...) for weapons
@export_file("*.glb", "*.scn") var scene: String = ""
@export_enum("Keep", "Partial", "Full") var hides_hair: int = 0
@export var offset := Transform3D.IDENTITY  ## fine placement relative to its socket
