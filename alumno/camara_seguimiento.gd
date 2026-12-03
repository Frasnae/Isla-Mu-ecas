extends Camera3D

# Puedes arrastrar AlmaNina aquí en el Inspector (si se queda vacío, la busca sola)
@export var objetivo: Node3D

# Posición relativa de la cámara respecto a la niña (X = lado, Y = altura, Z = distancia atrás)
@export var offset := Vector3(0.0, 3.6, 5.8)
# Punto del cuerpo al que mira la cámara (0.9 apunta al torso/cabeza en vez de los pies)
@export var desfase_mirada := Vector3(0.0, 0.9, 0.0)

# Qué tan rápido sigue la cámara (independiente de FPS)
@export var suavizado_posicion := 6.0
@export var suavizado_mirada := 10.0

# Zoom con la rueda del ratón
@export var zoom_min := 0.55
@export var zoom_max := 1.75
@export var paso_zoom := 0.12

# Evita que la cámara se hunda debajo de la isla o el agua
@export var altura_minima_agua := 0.35
@export var margen_terreno := 0.55

var _terreno: Node3D = null
var _punto_mirada := Vector3.ZERO
var _zoom_objetivo := 1.0
var _zoom_actual := 1.0


func _ready() -> void:
	current = true

	# Respaldo automático si no asignaste el objetivo en el Inspector
	if objetivo == null:
		objetivo = get_node_or_null("../AlmaNina")
	if objetivo == null and get_tree().current_scene != null:
		objetivo = get_tree().current_scene.find_child("AlmaNina", true, false) as Node3D

	_terreno = get_node_or_null("../TerrenoIsla")
	if _terreno == null and get_tree().current_scene != null:
		_terreno = get_tree().current_scene.find_child("TerrenoIsla", true, false) as Node3D

	# Coloca la cámara en su lugar desde el primer cuadro sin dar un brinco inicial
	if objetivo != null:
		global_position = _posicion_deseada()
		_punto_mirada = objetivo.global_position + desfase_mirada
		if not global_position.is_equal_approx(_punto_mirada):
			look_at(_punto_mirada, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_objetivo = clampf(_zoom_objetivo - paso_zoom, zoom_min, zoom_max)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_objetivo = clampf(_zoom_objetivo + paso_zoom, zoom_min, zoom_max)


func _process(delta: float) -> void:
	if objetivo == null:
		return

	# Suavizado exponencial (idéntico a 30, 60 o 144 FPS)
	var factor_pos := 1.0 - exp(-suavizado_posicion * delta)
	var factor_mirada := 1.0 - exp(-suavizado_mirada * delta)

	_zoom_actual = lerpf(_zoom_actual, _zoom_objetivo, 1.0 - exp(-8.0 * delta))

	var pos_deseada := _posicion_deseada()
	global_position = global_position.lerp(pos_deseada, factor_pos)

	# Asegura que la cámara nunca atraviese el suelo ni el agua
	var piso := _altura_minima_en(global_position.x, global_position.z)
	if global_position.y < piso:
		global_position.y = piso

	var mirada_deseada := objetivo.global_position + desfase_mirada
	_punto_mirada = _punto_mirada.lerp(mirada_deseada, factor_mirada)

	if not global_position.is_equal_approx(_punto_mirada):
		look_at(_punto_mirada, Vector3.UP)


func _posicion_deseada() -> Vector3:
	var pos := objetivo.global_position + offset * _zoom_actual
	var piso := _altura_minima_en(pos.x, pos.z)
	if pos.y < piso:
		pos.y = piso
	return pos


func _altura_minima_en(x: float, z: float) -> float:
	var minimo := altura_minima_agua
	if _terreno != null and _terreno.has_method("altura_en"):
		minimo = maxf(minimo, _terreno.altura_en(x, z) + margen_terreno)
	return minimo
