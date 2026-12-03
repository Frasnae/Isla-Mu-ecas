extends Node3D

# Reutilizamos tus librerías propias de mallas procedurales y matrices 4x4
const Mallas := preload("res://alumno/mallas.gd")
const Matrices := preload("res://alumno/matrices3d.gd")

# Colores editables desde el Inspector
@export var color_vestido := Color(0.76, 0.86, 0.95, 0.84)
@export var color_brillo := Color(0.45, 0.68, 0.90, 1.0)
@export var color_rostro_vacio := Color(0.06, 0.08, 0.12, 1.0)
@export var color_manos := Color(0.88, 0.93, 0.98, 1.0)

# Parámetros de movimiento y salto (editables desde el Inspector)
@export var velocidad := 3.2
@export var velocidad_giro := 10.0
@export var fuerza_salto := 5.5
@export var gravedad := 14.0
@export var nivel_minimo_agua := -0.10
@export var limite_x := 11.0
@export var limite_z := 8.0

# Parámetros de animación procedural (editables desde el Inspector)
@export var amplitud_flotado := 0.075
@export var velocidad_flotado := 2.4
@export var inclinacion_avance := 0.22
@export var velocidad_paso := 7.0

# Referencias a los pivotes y a los MeshInstance3D vacíos
@onready var cuerpo_pivote: Node3D = $CuerpoPivote
@onready var vestido: MeshInstance3D = $CuerpoPivote/Vestido
@onready var cabeza_pivote: Node3D = $CuerpoPivote/CabezaPivote
@onready var cabeza: MeshInstance3D = $CuerpoPivote/CabezaPivote/Cabeza
@onready var capucha: MeshInstance3D = $CuerpoPivote/CabezaPivote/Capucha
@onready var hombro_izq: Node3D = $CuerpoPivote/HombroIzq
@onready var manga_izq: MeshInstance3D = $CuerpoPivote/HombroIzq/MangaIzq
@onready var mano_izq: MeshInstance3D = $CuerpoPivote/HombroIzq/ManoIzq
@onready var hombro_der: Node3D = $CuerpoPivote/HombroDer
@onready var manga_der: MeshInstance3D = $CuerpoPivote/HombroDer/MangaDer
@onready var mano_der: MeshInstance3D = $CuerpoPivote/HombroDer/ManoDer

var _terreno: Node3D = null
var _muelle: Node3D = null
var _esta_moviendose := false
var _velocidad_y := 0.0
var _en_suelo := true

# Estado interno para animaciones suaves
var _tiempo := 0.0
var _fase_paso := 0.0
var _factor_movimiento := 0.0
var _factor_aire := 0.0
var _impacto_aterrizaje := 0.0


func _ready() -> void:
	_construir_figura()
	_terreno = get_node_or_null("../TerrenoIsla")
	_muelle = get_node_or_null("../Entorno/Muelle")
	global_position.y = _altura_suelo_en(global_position.x, global_position.z)
	set_process(true)


func _process(delta: float) -> void:
	# 1) Movimiento horizontal con flechas (ui_*) o WASD
	var entrada_x := Input.get_axis("ui_left", "ui_right")
	var entrada_z := Input.get_axis("ui_up", "ui_down")
	if entrada_x == 0.0:
		entrada_x = float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	if entrada_z == 0.0:
		entrada_z = float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))

	var direccion := Vector3(entrada_x, 0.0, entrada_z)

	if direccion.length() > 0.0:
		direccion = direccion.normalized()
		_esta_moviendose = true

		global_position.x += direccion.x * velocidad * delta
		global_position.z += direccion.z * velocidad * delta

		global_position.x = clampf(global_position.x, -limite_x, limite_x)
		global_position.z = clampf(global_position.z, -limite_z, limite_z)

		var angulo_objetivo := atan2(-direccion.x, -direccion.z)
		var factor_giro := 1.0 - exp(-velocidad_giro * delta)
		rotation.y = lerp_angle(rotation.y, angulo_objetivo, factor_giro)
	else:
		_esta_moviendose = false

	# 2) Salto y gravedad independientes de FPS
	var altura_suelo := _altura_suelo_en(global_position.x, global_position.z)

	if _en_suelo:
		if Input.is_action_just_pressed("ui_accept"):
			_velocidad_y = fuerza_salto
			_en_suelo = false
		elif global_position.y - altura_suelo > 0.15:
			_en_suelo = false
		else:
			global_position.y = altura_suelo
			_velocidad_y = 0.0

	if not _en_suelo:
		_velocidad_y -= gravedad * delta
		global_position.y += _velocidad_y * delta

		if global_position.y <= altura_suelo:
			_impacto_aterrizaje = clampf(absf(_velocidad_y) * 0.022, 0.0, 0.14)
			global_position.y = altura_suelo
			_velocidad_y = 0.0
			_en_suelo = true

	# 3) Animación procedural de flotado, desplazamiento y salto
	_actualizar_animacion(delta)


func _actualizar_animacion(delta: float) -> void:
	_tiempo += delta
	if _esta_moviendose and _en_suelo:
		_fase_paso += delta * velocidad_paso

	# Mezclas exponenciales suaves (independientes de FPS)
	var suavizado := 1.0 - exp(-8.5 * delta)
	_factor_movimiento = lerpf(_factor_movimiento, 1.0 if _esta_moviendose else 0.0, suavizado)
	_factor_aire = lerpf(_factor_aire, 0.0 if _en_suelo else 1.0, suavizado)
	_impacto_aterrizaje = lerpf(_impacto_aterrizaje, 0.0, 1.0 - exp(-10.0 * delta))

	var onda_flotado := sin(_tiempo * velocidad_flotado)
	var onda_desfasada := sin(_tiempo * velocidad_flotado - 0.9)
	var paso_sen := sin(_fase_paso)
	var paso_doble := absf(sin(_fase_paso))

	# --- 1) CuerpoPivote: flotado vertical, inclinación al avanzar y amortiguación ---
	var altura_flotado := (amplitud_flotado * (0.5 + 0.5 * onda_flotado)) * (1.0 - _factor_aire * 0.7)
	var vaiven_paso := 0.035 * paso_doble * _factor_movimiento * (1.0 - _factor_aire)
	var desplazamiento_y := altura_flotado + vaiven_paso - _impacto_aterrizaje

	var inclinacion_salto := clampf(_velocidad_y * 0.035, -0.22, 0.22) * _factor_aire
	var cabeceo_cuerpo := -inclinacion_avance * _factor_movimiento - inclinacion_salto - _impacto_aterrizaje * 0.7
	var balanceo_cuerpo := (0.04 * sin(_tiempo * 1.4)) + (0.06 * paso_sen * _factor_movimiento * (1.0 - _factor_aire))

	cuerpo_pivote.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(balanceo_cuerpo),
		Matrices.rotar_x(cabeceo_cuerpo),
		Matrices.trasladar(Vector3(0.0, desplazamiento_y, 0.0)),
	]))

	# --- 2) CabezaPivote: ladeo espectral y compensación de mirada ---
	var ladeo_cabeza := 0.09 * sin(_tiempo * 1.15) - balanceo_cuerpo * 0.45
	var cabeceo_cabeza := 0.05 * onda_desfasada + (inclinacion_avance * 0.65 * _factor_movimiento) + clampf(_velocidad_y * 0.045, -0.25, 0.25) * _factor_aire

	cabeza_pivote.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(ladeo_cabeza),
		Matrices.rotar_x(cabeceo_cabeza),
		Matrices.trasladar(Vector3(0.0, 0.86, 0.0)),
	]))

	# --- 3) Brazos: flotado en reposo, braceo al caminar y apertura al saltar ---
	var apertura_base := 0.26 + 0.07 * onda_desfasada
	var apertura_salto := (0.48 + clampf(-_velocidad_y * 0.04, -0.10, 0.25)) * _factor_aire
	var apertura_total := apertura_base + apertura_salto + _impacto_aterrizaje * 0.9

	var braceo_caminata := 0.34 * paso_sen * _factor_movimiento * (1.0 - _factor_aire)
	var arrastre_avance := -0.20 * _factor_movimiento
	var elevacion_aire := (0.28 + clampf(_velocidad_y * 0.03, -0.15, 0.20)) * _factor_aire
	var gesto_reposo := 0.08 * sin(_tiempo * 1.9 + 0.6)

	var rot_x_izq := 0.18 + gesto_reposo + arrastre_avance + braceo_caminata + elevacion_aire
	var rot_x_der := 0.18 - gesto_reposo + arrastre_avance - braceo_caminata + elevacion_aire

	hombro_izq.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(-apertura_total),
		Matrices.rotar_x(rot_x_izq),
		Matrices.trasladar(Vector3(-0.15, 0.77, 0.0)),
	]))

	hombro_der.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(apertura_total),
		Matrices.rotar_x(rot_x_der),
		Matrices.trasladar(Vector3(0.15, 0.77, 0.0)),
	]))


func _altura_suelo_en(x: float, z: float) -> float:
	var altura := nivel_minimo_agua

	if _terreno != null and _terreno.has_method("altura_en"):
		altura = maxf(altura, _terreno.altura_en(x, z))

	if _muelle != null and "tamano_tabla" in _muelle:
		var local_muelle: Vector3 = _muelle.to_local(Vector3(x, _muelle.global_position.y, z))
		var mitad: Vector3 = _muelle.tamano_tabla * 0.5
		if absf(local_muelle.x) <= mitad.x and absf(local_muelle.z) <= mitad.z:
			var superficie_muelle: float = _muelle.global_position.y + mitad.y
			altura = maxf(altura, superficie_muelle)

	return altura


func _construir_figura() -> void:
	var mat_tela := _crear_material_fantasma(color_vestido, 0.35, true)
	var mat_manos := _crear_material_fantasma(color_manos, 0.25, false)
	var mat_rostro := StandardMaterial3D.new()
	mat_rostro.albedo_color = color_rostro_vacio
	mat_rostro.roughness = 0.95

	var perfil_vestido := PackedVector2Array([
		Vector2(0.30, 0.08),
		Vector2(0.25, 0.26),
		Vector2(0.18, 0.50),
		Vector2(0.13, 0.66),
		Vector2(0.15, 0.79),
		Vector2(0.08, 0.86),
		Vector2(0.01, 0.87),
	])
	vestido.mesh = Mallas.a_arraymesh(Mallas.revolucion(perfil_vestido, 20))
	vestido.material_override = mat_tela

	cabeza_pivote.transform = Matrices.a_transform3d(
		Matrices.trasladar(Vector3(0.0, 0.86, 0.0))
	)

	cabeza.mesh = Mallas.a_arraymesh(Mallas.esfera(0.13, 12, 18))
	cabeza.material_override = mat_rostro
	cabeza.transform = Matrices.a_transform3d(
		Matrices.trasladar(Vector3(0.0, 0.14, 0.0))
	)

	var perfil_capucha := PackedVector2Array([
		Vector2(0.155, 0.00),
		Vector2(0.175, 0.09),
		Vector2(0.160, 0.19),
		Vector2(0.095, 0.28),
		Vector2(0.015, 0.35),
	])
	capucha.mesh = Mallas.a_arraymesh(Mallas.revolucion(perfil_capucha, 18))
	capucha.material_override = mat_tela
	capucha.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_x(PI / 2.0 + 0.16),
		Matrices.trasladar(Vector3(0.0, 0.145, -0.085)),
	]))

	var perfil_manga := PackedVector2Array([
		Vector2(0.062, -0.32),
		Vector2(0.050, -0.16),
		Vector2(0.048, -0.02),
		Vector2(0.012, 0.02),
	])
	var malla_manga := Mallas.a_arraymesh(Mallas.revolucion(perfil_manga, 14))
	var malla_mano := Mallas.a_arraymesh(Mallas.esfera(0.042, 10, 14))

	hombro_izq.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(-0.26),
		Matrices.rotar_x(0.18),
		Matrices.trasladar(Vector3(-0.15, 0.77, 0.0)),
	]))
	manga_izq.mesh = malla_manga
	manga_izq.material_override = mat_tela
	mano_izq.mesh = malla_mano
	mano_izq.material_override = mat_manos
	mano_izq.transform = Matrices.a_transform3d(
		Matrices.trasladar(Vector3(0.0, -0.34, 0.0))
	)

	hombro_der.transform = Matrices.a_transform3d(Matrices.componer([
		Matrices.rotar_z(0.26),
		Matrices.rotar_x(0.18),
		Matrices.trasladar(Vector3(0.15, 0.77, 0.0)),
	]))
	manga_der.mesh = malla_manga
	manga_der.material_override = mat_tela
	mano_der.mesh = malla_mano
	mano_der.material_override = mat_manos
	mano_der.transform = Matrices.a_transform3d(
		Matrices.trasladar(Vector3(0.0, -0.34, 0.0))
	)


func _crear_material_fantasma(color_base: Color, energia_brillo: float, doble_cara: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_base
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission = color_brillo
	mat.emission_energy_multiplier = energia_brillo
	if color_base.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if doble_cara:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
