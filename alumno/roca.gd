extends MeshInstance3D

const Mallas := preload("res://alumno/mallas.gd")

@export var radio := 0.85
@export var bandas := 10
@export var segmentos := 14
@export var semilla := 1.0


func _ready() -> void:
	mesh = Mallas.a_arraymesh(generar_malla_roca())


func generar_malla_roca() -> Dictionary:
	var base := Mallas.esfera(radio, bandas, segmentos)
	var vertices: PackedVector3Array = base["vertices"]
	var indices: PackedInt32Array = base["indices"]

	for i in range(vertices.size()):
		var p := vertices[i]
		# Deformación angular suave para dar aspecto rocoso sin agujeros en la malla
		var rugosidad := 1.0 + 0.22 * sin(p.x * 4.5 + semilla) * cos(p.z * 4.0 - semilla * 0.7) + 0.12 * sin(p.y * 5.5 + semilla * 1.3)
		p.x *= rugosidad
		p.y *= rugosidad * 0.75
		p.z *= rugosidad
		vertices[i] = p

	return {
		"vertices": vertices,
		"normales": Mallas.normales_suaves(vertices, indices),
		"indices": indices,
	}
