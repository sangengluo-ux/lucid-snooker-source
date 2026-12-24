extends RefCounted

## Visual-only replacement for the recovered table mesh.
## Physics, pockets, ball positions and cues remain driven by table_physics.gd.
const ENABLED := true
const MODEL_PATH := "res://external-assets/sketchfab-mark-peters-pool-table/pool-table-billiard-with-cues-balls.glb"

## The imported model is authored with its feet near y=0 and cloth near y=0.79.
## The gameplay table uses cloth level y=0 and floor near y=-0.818.
const SOURCE_CLOTH_Y := 0.790
const TARGET_CLOTH_Y := 0.0

## First-pass alignment. The source is an approximately 8 ft pool table;
## x/z are enlarged toward the recovered snooker playfield. Tune visually.
const TABLE_SCALE := Vector3(1.70, 1.04, 1.70)

static func install(parent: Node3D, original_table: Node3D) -> Node3D:
	if not ENABLED:
		return null
	if original_table != null:
		original_table.visible = false

	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("External table model failed to load: " + MODEL_PATH)
		return null

	var table := packed.instantiate() as Node3D
	table.name = "ExternalTableVisual"
	table.scale = TABLE_SCALE
	table.position.y = TARGET_CLOTH_Y - SOURCE_CLOTH_Y * TABLE_SCALE.y

	_hide_loose_props(table)
	_configure_meshes(table)
	parent.add_child(table)
	return table

static func _hide_loose_props(root: Node3D) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null:
			continue
		if not _is_table_mesh(mesh_instance):
			mesh_instance.visible = false

static func _is_table_mesh(mesh_instance: MeshInstance3D) -> bool:
	if mesh_instance.mesh == null:
		return false
	for surface in mesh_instance.mesh.get_surface_count():
		var material := mesh_instance.mesh.surface_get_material(surface)
		if material != null and "PoolTable_MTL" in material.resource_name:
			return true
	return false

static func _configure_meshes(root: Node3D) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or not mesh_instance.visible:
			continue
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
