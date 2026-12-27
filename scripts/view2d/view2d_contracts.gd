class_name View2DContracts
extends RefCounted

const TILE_PX := 96.0
const BOARD_SIZE := 8
const BOARD_PX := 768.0
const BOARD_HALF := 384.0

const COL_INK := Color("#0B0E14")
const COL_BG := Color("#131922")
const COL_TILE_DARK := Color("#1D2633")
const COL_TILE_LIGHT := Color("#243042")
const COL_GRID := Color("#36475E")
const COL_P1_MAIN := Color("#2EC4B6")
const COL_P1_ACCENT := Color("#F2B705")
const COL_P2_MAIN := Color("#E63946")
const COL_P2_ACCENT := Color("#F1EFE9")
const COL_NOISE := Color("#F4A261")
const COL_DF := Color("#4CC9F0")
const COL_SHRINK := Color("#9E1B28")
const COL_FLASH := Color("#FFF6D6")

static func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.y) - 3.5) * TILE_PX, (float(cell.x) - 3.5) * TILE_PX)

static func local_to_cell(pos: Vector2) -> Vector2i:
	var c := int(floor((pos.x + BOARD_HALF) / TILE_PX))
	var r := int(floor((pos.y + BOARD_HALF) / TILE_PX))
	if r < 0 or r >= BOARD_SIZE or c < 0 or c >= BOARD_SIZE:
		return Vector2i(-1, -1)
	return Vector2i(r, c)
