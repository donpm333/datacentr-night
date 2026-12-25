class_name NightProps
extends RefCounted


static func material(color: Color, metallic := 0.0, glow := Color.BLACK) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = metallic
	finish.roughness = 0.38
	finish.emission_enabled = glow != Color.BLACK
	finish.emission = glow
	return finish


static func box(
	parent: Node3D, at: Vector3, size: Vector3, finish: Material
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place(parent, mesh, at, finish)


static func oval(
	parent: Node3D, at: Vector3, size: Vector3, finish: Material
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance := _place(parent, mesh, at, finish)
	instance.scale = size
	return instance


static func tube(
	parent: Node3D, at: Vector3, top: float, bottom: float, height: float, finish: Material
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	return _place(parent, mesh, at, finish)


static func label(parent: Node3D, at: Vector3, title: String, color: Color) -> Label3D:
	var sign := Label3D.new()
	sign.position = at
	sign.text = title
	sign.modulate = color
	sign.pixel_size = 0.003
	sign.font_size = 32
	sign.outline_size = 5
	parent.add_child(sign)
	return sign


static func build_hatch(parent: Node3D, at: Vector3) -> OmniLight3D:
	var steel := material(Color("#373d42"), 0.8)
	var rim := material(Color("#a88449"), 0.65)
	tube(parent, at - Vector3.UP * 0.052, 0.58, 0.58, 0.11, rim)
	tube(parent, at - Vector3.UP * 0.025, 0.51, 0.51, 0.06, steel)
	for index: int in range(-2, 3):
		box(parent, at + Vector3(index * 0.14, 0.01, 0), Vector3(0.065, 0.02, 0.66), rim)

	var lamp := OmniLight3D.new()
	lamp.name = "HatchBeacon"
	lamp.position = at + Vector3(0.42, 2.67, -0.02)
	lamp.light_color = Color("#d69b58")
	lamp.omni_range = 4.1
	lamp.light_volumetric_fog_energy = 1.5
	parent.add_child(lamp)
	var amber := material(Color("#68452b"), 0.45, Color("#923d20"))
	box(lamp, Vector3(0, 0.07, 0), Vector3(0.22, 0.11, 0.22), steel)
	tube(lamp, Vector3.ZERO, 0.073, 0.080, 0.075, amber)
	_add_hatch_steam(parent, at)
	return lamp


static func _add_hatch_steam(parent: Node3D, at: Vector3) -> void:
	var plume := CPUParticles3D.new()
	plume.name = "HatchSteam"
	plume.position = at + Vector3.UP * 0.045
	plume.amount = 16
	plume.lifetime = 2.5
	plume.preprocess = 2.2
	plume.direction = Vector3.UP
	plume.spread = 27.0
	plume.gravity = Vector3(0.05, 0.04, 0.0)
	plume.initial_velocity_min = 0.22
	plume.initial_velocity_max = 0.53
	plume.scale_amount_min = 0.6
	plume.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	plume.color_ramp = fade

	var edges := Gradient.new()
	edges.colors = PackedColorArray([Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = edges
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32

	var mist := material(Color("#96a5ac"))
	mist.albedo_texture = texture
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist.vertex_color_use_as_albedo = true
	var puff := QuadMesh.new()
	puff.size = Vector2(0.58, 0.58)
	puff.material = mist
	plume.mesh = puff
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plume)


static func build_disposal(parent: Node3D) -> StandardMaterial3D:
	var blue := material(Color("#365461"), 0.6)
	var steel := material(Color("#202d33"), 0.7)
	var indicator := material(Color("#49756a"), 0.2, Color("#43d38b"))
	indicator.emission_energy_multiplier = 0.25
	box(parent, Vector3(0, 0.39, 0), Vector3(0.68, 0.78, 0.55), blue)
	box(parent, Vector3(0, 0.76, 0), Vector3(0.75, 0.07, 0.60), steel)
	box(parent, Vector3(0, 0.62, 0.282), Vector3(0.26, 0.07, 0.02), indicator)
	label(parent, Vector3(0, 0.48, 0.286), "УТИЛИЗАТОР", Color("#afead2"))
	return indicator


static func build_vacuum(parent: Node3D, beam: MeshInstance3D) -> void:
	var red := material(Color("#ad312e"), 0.48)
	var dark := material(Color("#272b34"), 0.55)
	var glass := material(Color(0.48, 0.83, 0.88, 0.36), 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cyan := material(Color("#72e5f5"), 0.1, Color("#52adce"))
	box(parent, Vector3(0, -0.015, 0.02), Vector3(0.23, 0.17, 0.37), red)
	var tank := tube(parent, Vector3(0, 0.075, 0.03), 0.079, 0.079, 0.22, glass)
	tank.rotation.x = PI * 0.5
	for cap_z: float in [-0.08, 0.14]:
		var cap := tube(parent, Vector3(0, 0.075, cap_z), 0.084, 0.084, 0.025, dark)
		cap.rotation.x = PI * 0.5
	var nozzle := tube(parent, Vector3(0, -0.01, -0.28), 0.052, 0.070, 0.29, dark)
	nozzle.rotation.x = PI * 0.5
	box(parent, Vector3(-0.084, 0.073, -0.10), Vector3(0.028, 0.04, 0.11), cyan)
	# Thin, soft cyan cone from the nozzle towards the centre of the view.
	var shape := CylinderMesh.new()
	shape.top_radius = 0.047
	shape.bottom_radius = 0.30
	shape.height = 0.83
	shape.radial_segments = 18
	var mist := material(Color(0.32, 0.78, 1.0, 0.13), 0.0, Color("#277395"))
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.mesh = shape
	beam.material_override = mist
	beam.position = Vector3(-0.074, 0.064, -0.82)
	beam.rotation = Vector3(PI * 0.5 + 0.14, 0.19, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)


static func _place(
	parent: Node3D, mesh: Mesh, at: Vector3, finish: Material
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = finish
	instance.position = at
	parent.add_child(instance)
	return instance
