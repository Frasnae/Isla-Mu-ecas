extends Node3D

const Mallas := preload("res://alumno/mallas.gd")
const Matrices := preload("res://alumno/matrices3d.gd")
const Fractales := preload("res://alumno/fractales.gd")

@export var nivel := 3
@export var altura_tronco := 1.1
@export var radio_base := 0.11
@export var factor_escala := 0.72
@export var angulo_rama := 0.48
@export var color_madera := Color("#3b2f28")

var _malla_segmento: ArrayMesh
var _material_madera: StandardMaterial3D
var _cantidad_puntas := 0


func _ready() -> void:
	_material_madera = StandardMaterial3D.new()
	_material_madera.albedo_color = color_madera
	_material_madera.roughness = 0.88
	_malla_segmento = _crear_malla_rama()
	construir_arbol(nivel)


func construir_arbol(nuevo_nivel: int) -> void:
	nivel = clampi(nuevo_nivel, 0, 5)
	for hijo in get_children():
		hijo.queue_free()
	_cantidad_puntas = 0

	var raiz_matriz := Matrices.identidad()
	_ramificar(raiz_matriz, altura_tronco, radio_base, nivel)


func _ramificar(transform_actual: Matrices.Matriz4, largo: float, radio: float, niveles_restantes: int) -> void:
	var escalado_rama := Matrices.componer([
		Matrices.escalar(Vector3(radio / radio_base, largo / altura_tronco, radio / radio_base)),
		transform_actual,
	])

	var instancia := MeshInstance3D.new()
	instancia.mesh = _malla_segmento
	instancia.material_override = _material_madera
	instancia.transform = Matrices.a_transform3d(escalado_rama)
	add_child(instancia)

	if niveles_restantes <= 0:
		_cantidad_puntas += 1
		return

	var punta_local := Vector3(0.0, largo, 0.0)
	var siguiente_largo := largo * factor_escala
	var siguiente_radio := radio * factor_escala

	# 3 ramas secundarias separadas alrededor de Y e inclinadas hacia afuera (crecimiento x3 por nivel)
	var azimuts := [0.0, TAU / 3.0, 2.0 * TAU / 3.0]
	for az in azimuts:
		var rama_local := Matrices.componer([
			Matrices.rotar_z(angulo_rama),
			Matrices.rotar_y(az),
			Matrices.trasladar(punta_local),
		])
		var siguiente_transform := Matrices.componer([rama_local, transform_actual])
		_ramificar(siguiente_transform, siguiente_largo, siguiente_radio, niveles_restantes - 1)


func _crear_malla_rama() -> ArrayMesh:
	# Perfil de tronco/rama ligeramente ahusado de abajo (y=0) hacia arriba (y=altura_tronco)
	var perfil := PackedVector2Array([
		Vector2(radio_base, 0.0),
		Vector2(radio_base * 0.85, altura_tronco * 0.5),
		Vector2(radio_base * 0.68, altura_tronco),
	])
	return Mallas.a_arraymesh(Mallas.revolucion(perfil, 10))


func total_puntas() -> int:
	return _cantidad_puntas
