class_name AnimSet
extends Resource
## A shared animation library (retargeted onto the humanoid profile) and per-clip hit frames.

@export var id: String = "humanoid"
@export_file("*.res", "*.tres") var library: String = ""
@export var hit_times := {}                 ## clip name -> seconds of the hit frame
