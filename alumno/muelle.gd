extends MeshInstance3D

const Mallas := preload("res://alumno/mallas.gd")

@export var tamano_tabla := Vector3(2.4, 0.14, 1.1)
@export var color_muelle := Color("#4a3728")


func _ready() -> void:
	mesh = Mallas.a_arraymesh(Mallas.malla_caja(tamano_tabla))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_muelle
	mat.roughness = 0.85
	material_override = mat
