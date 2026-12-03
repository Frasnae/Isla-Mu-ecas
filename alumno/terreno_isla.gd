@tool
extends MeshInstance3D

const Mallas := preload("res://alumno/mallas.gd")

@export var ancho := 20.0:
	set(valor):
		ancho = valor
		_actualizar_isla_editor()

@export var largo := 12.0:
	set(valor):
		largo = valor
		_actualizar_isla_editor()

@export var columnas := 48:
	set(valor):
		columnas = max(1, valor)
		_actualizar_isla_editor()

@export var filas := 32:
	set(valor):
		filas = max(1, valor)
		_actualizar_isla_editor()

@export var altura_maxima := 0.85:
	set(valor):
		altura_maxima = valor
		_actualizar_isla_editor()

func _actualizar_isla_editor() -> void:
	# Evita ejecutar antes de que el nodo esté listo o mientras se edita la escena
	if not is_node_ready() and Engine.is_editor_hint():
		return
	mesh = Mallas.a_arraymesh(generar_malla_isla())
	material_override = _crear_material_terreno()

func _ready() -> void:
	mesh = Mallas.a_arraymesh(generar_malla_isla())
	material_override = _crear_material_terreno()


func generar_malla_isla() -> Dictionary:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()

	var mitad_x := ancho * 0.5
	var mitad_z := largo * 0.5

	for iz in range(filas + 1):
		var vz := float(iz) / float(filas)
		var z := -mitad_z + vz * largo
		# Coordenada normalizada de -1 a 1 en Z
		var nz := (vz - 0.5) * 2.0

		for ix in range(columnas + 1):
			var vx := float(ix) / float(columnas)
			var x := -mitad_x + vx * ancho
			# Coordenada normalizada de -1 a 1 en X
			var nx := (vx - 0.5) * 2.0

			var y := _altura_isla(nx, nz)
			vertices.append(Vector3(x, y, z))

	var stride := columnas + 1
	for iz in range(filas):
		for ix in range(columnas):
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1

			# Orden horario visto desde arriba (+Y) para que la cara frontal mire hacia arriba,
			# igual que en mallas.gd.
			indices.append_array([a, b, c, b, d, c])

	var normales := Mallas.normales_suaves(vertices, indices)
	return {
		"vertices": vertices,
		"normales": normales,
		"indices": indices,
	}


func _altura_isla(nx: float, nz: float) -> float:
	# Ángulo alrededor del centro para dar forma irregular tipo boceto (no un óvalo simétrico)
	var angulo := atan2(nz, nx)

	# Más ancha hacia la derecha (nx > 0) y con ondulaciones orgánicas en la orilla
	var ensanche_x := 1.0 + 0.28 * clampf(nx, 0.0, 1.0)
	var onda_borde := 1.0 + 0.14 * sin(angulo * 3.0 + 0.5) + 0.08 * cos(angulo * 5.0 - 0.8)

	# Pequeña hendidura en la parte superior central/derecha
	var muesca_arriba := 0.22 * exp(-((nx - 0.15) * (nx - 0.15) * 9.0 + (nz + 0.75) * (nz + 0.75) * 14.0))

	var rx := nx / (0.95 * ensanche_x * onda_borde)
	var rz := nz / (0.72 * onda_borde)
	var dist2 := rx * rx + rz * rz + muesca_arriba

	var forma_isla := clampf(1.0 - dist2, 0.0, 1.0)
	forma_isla = forma_isla * forma_isla * (3.0 - 2.0 * forma_isla)

	# Relieve interno suave con muelle más bajo arriba a la izquierda
	var relieve := 0.26 * sin(nx * 4.5 + 0.4) * cos(nz * 3.8 - 0.3) + 0.12 * cos((nx - nz) * 6.5)
	var factor_muelle := smoothstep(0.0, 0.65, Vector2(nx + 0.72, nz + 0.45).length())
	var altura := forma_isla * (altura_maxima * 0.7 + relieve * factor_muelle)

	return altura - 0.28 * (1.0 - forma_isla)

func _crear_material_terreno() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#293b32")
	mat.roughness = 0.82
	mat.metallic = 0.05

	# Textura propia de 64x64 píxeles generada con patrón trigonométrico simple
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var u := float(x) / 64.0
			var v := float(y) / 64.0
			var grano := 0.88 + 0.12 * sin(u * TAU * 6.0 + cos(v * TAU * 4.0))
			var t := clampf(grano, 0.0, 1.0)
			img.set_pixel(x, y, Color(t, t, t, 1.0))

	mat.albedo_texture = ImageTexture.create_from_image(img)
	return mat
	
func altura_en(x_mundo: float, z_mundo: float) -> float:
	var local := to_local(Vector3(x_mundo, 0.0, z_mundo))
	var nx := local.x / (ancho * 0.5)
	var nz := local.z / (largo * 0.5)
	if absf(nx) > 1.0 or absf(nz) > 1.0:
		return global_position.y - 0.28
	return global_position.y + _altura_isla(nx, nz)
