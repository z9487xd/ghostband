class_name ViewContracts
extends RefCounted

const BOARD_SURFACE_Y := 0.12
const TILE_SIZE := 1.0
const BOARD_ORIGIN_OFFSET := -3.5

# Required public API on Board3DView (scripts/view/board_3d_view.gd):
# signals: cell_clicked(cell: Vector2i, button_index: int), cell_double_clicked(cell: Vector2i),
#          cell_hovered(cell: Vector2i), unit_selected(unit_id: String)
# methods: apply_snapshot(snapshot: Dictionary), play_events(events: Array, audio_cues: Array),
#          handle_events(events: Array, audio_cues: Array),
#          set_highlights(valid_cells: Array, preview_cells: Array, mode: String),
#          set_selected_unit(unit_id: String), set_deploy_preview(placements: Array, valid_rows: Array),
#          clear_deploy_preview(), toggle_camera_mode() -> bool, focus_cell(cell: Vector2i),
#          reset_camera(), get_camera_rig() -> Node3D, get_vfx_manager() -> Node3D,
#          get_token_nodes() -> Dictionary, cell_to_world(cell: Vector2i, y_offset: float = 0.0) -> Vector3,
#          world_to_cell(world_pos: Vector3) -> Vector2i

# Required public API on VFXChoreographer (scripts/view/vfx_choreographer.gd):
# methods: setup(board_view: Node3D, camera_rig: Node3D), play_event(ev: Dictionary) -> Node3D,
#          play_batch(events: Array) -> int, get_supported_vfx_keys() -> Array[String],
#          spawn_by_key(vfx_key: String, origin_cell: Vector2i, target_cell: Vector2i, extra: Dictionary = {}) -> Node3D

# Required public API on UnitHoverCard (scripts/ui/unit_hover_card.gd):
# methods: set_enabled(enabled: bool), is_enabled() -> bool,
#          show_for_cell(cell: Vector2i, snapshot: Dictionary, screen_pos: Vector2), hide_card()

# Required public API on ThemeFactory (scripts/ui/theme_factory.gd):
# static methods: build_cold_war_theme() -> Theme, style_panel(ctrl: Control, variant: String = "dossier"),
#                 style_button(btn: Button, variant: String = "primary"), get_division_color(division: String) -> Color

static func cell_to_world_pos(cell: Vector2i, y_offset: float = 0.0) -> Vector3:
	return Vector3(
		(float(cell.y) + BOARD_ORIGIN_OFFSET) * TILE_SIZE,
		BOARD_SURFACE_Y + y_offset,
		(float(cell.x) + BOARD_ORIGIN_OFFSET) * TILE_SIZE
	)

static func world_to_cell_pos(world_pos: Vector3) -> Vector2i:
	var c := int(floor((world_pos.x / TILE_SIZE) - BOARD_ORIGIN_OFFSET + 0.5))
	var r := int(floor((world_pos.z / TILE_SIZE) - BOARD_ORIGIN_OFFSET + 0.5))
	if r < 0 or r >= 8 or c < 0 or c >= 8:
		return Vector2i(-1, -1)
	return Vector2i(r, c)
