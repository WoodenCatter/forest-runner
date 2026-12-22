extends RefCounted
## Shared by contact simulation and model placement; rows count once across lanes.
const MODULE_SIZE := 2.9
const ROW_SPACING := 2.5

static func row_count(depth: float) -> int:
	return maxi(1, int(ceil((depth - MODULE_SIZE) / ROW_SPACING)) + 1)

static func row_offset(index: int, depth: float) -> float:
	var rows := row_count(depth)
	return 0.0 if rows == 1 else (depth - MODULE_SIZE) * float(index) / float(rows - 1)
