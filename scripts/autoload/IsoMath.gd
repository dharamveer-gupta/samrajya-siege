extends Node

## Pure 2:1 Isometric coordinate math for Samrajya Siege.
## Tile corners: grid_to_world(gx, gy) gives the top diamond vertex.

const GRID_SIZE: int = 20
const TILE_W: float = 84.0
const TILE_H: float = 42.0


func grid_to_world(gx: float, gy: float) -> Vector2:
	return Vector2(
		(gx - gy) * (TILE_W * 0.5),
		(gx + gy) * (TILE_H * 0.5)
	)


func world_to_grid(pos: Vector2) -> Vector2:
	var hw: float = TILE_W * 0.5
	var hh: float = TILE_H * 0.5
	var gx: float = (pos.x / hw + pos.y / hh) * 0.5
	var gy: float = (pos.y / hh - pos.x / hw) * 0.5
	return Vector2(gx, gy)


func is_inside_grid(gx: int, gy: int, size: int = 1) -> bool:
	return gx >= 0 and gy >= 0 and (gx + size) <= GRID_SIZE and (gy + size) <= GRID_SIZE


func footprint_center_world(gx: int, gy: int, size: int) -> Vector2:
	return grid_to_world(float(gx) + float(size) * 0.5, float(gy) + float(size) * 0.5)


func map_center_world() -> Vector2:
	return grid_to_world(float(GRID_SIZE) * 0.5, float(GRID_SIZE) * 0.5)
