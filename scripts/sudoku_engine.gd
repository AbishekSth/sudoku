class_name SudokuEngine
extends RefCounted

const FULL_MASK: int = 0x3FE # Bits 1..9 set

const DIFFICULTIES := {
	"easy": {"label": "Easy", "target_clues": 42, "base_points": 50},
	"medium": {"label": "Medium", "target_clues": 34, "base_points": 80},
	"hard": {"label": "Hard", "target_clues": 28, "base_points": 120},
	"expert": {"label": "Expert", "target_clues": 24, "base_points": 180},
}

const VARIANTS := {
	"classic": {"label": "Classic 9×9", "desc": "Rows, columns, and 3×3 boxes"},
	"x_sudoku": {"label": "Diagonal X", "desc": "Plus both main diagonals 1–9"},
}

const MODES := {
	"standard": {"label": "Standard", "desc": "3 lives, balanced pace", "max_mistakes": 3},
	"zen": {"label": "Zen", "desc": "No lives limit, pure calm", "max_mistakes": 0},
	"blitz": {"label": "Blitz", "desc": "3 lives, 1.5× combo score", "max_mistakes": 3},
}


static func box_of(r: int, c: int) -> int:
	return int(r / 3.0) * 3 + int(c / 3.0)


static func idx_of(r: int, c: int) -> int:
	return r * 9 + c


static func generate_puzzle(
	difficulty: String,
	variant: String,
	seed_val: int = 0
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var is_x: bool = (variant == "x_sudoku")
	var solution: Array[int] = _generate_full_grid(is_x, rng)
	var puzzle: Array[int] = solution.duplicate()

	var diff_info: Dictionary = DIFFICULTIES.get(difficulty, DIFFICULTIES["medium"])
	var target_clues: int = int(diff_info["target_clues"])
	if is_x:
		# Diagonals add extra constraints, so slightly fewer clues can still be unique/fair
		target_clues = maxi(21, target_clues - 2)

	# Build symmetric index pairs (0..40)
	var pairs: Array[int] = []
	for i in range(41):
		pairs.append(i)
	_shuffle_int_array(pairs, rng)

	var clues: int = 81
	var start_ms: int = Time.get_ticks_msec()

	for i in pairs:
		if clues <= target_clues:
			break
		if Time.get_ticks_msec() - start_ms > 240:
			break

		var j: int = 80 - i
		var old_i: int = puzzle[i]
		var old_j: int = puzzle[j]
		if old_i == 0:
			continue

		var remove_count: int = 1 if i == j else 2
		if clues - remove_count < target_clues and remove_count == 2:
			# Try removing just one cell to land cleanly on target
			puzzle[i] = 0
			if count_solutions(puzzle, is_x, 2) == 1:
				clues -= 1
			else:
				puzzle[i] = old_i
			continue

		puzzle[i] = 0
		puzzle[j] = 0
		if count_solutions(puzzle, is_x, 2) == 1:
			clues -= remove_count
		else:
			puzzle[i] = old_i
			puzzle[j] = old_j

	# Second pass on individual cells if still well above target (helps Expert/Hard)
	if clues > target_clues and Time.get_ticks_msec() - start_ms < 220:
		var singles: Array[int] = []
		for i in range(81):
			if puzzle[i] != 0:
				singles.append(i)
		_shuffle_int_array(singles, rng)
		for i in singles:
			if clues <= target_clues:
				break
			if Time.get_ticks_msec() - start_ms > 250:
				break
			var old_v: int = puzzle[i]
			puzzle[i] = 0
			if count_solutions(puzzle, is_x, 2) == 1:
				clues -= 1
			else:
				puzzle[i] = old_v

	return {
		"puzzle": puzzle,
		"solution": solution,
		"clues": clues,
		"difficulty": difficulty,
		"variant": variant,
	}


static func get_daily_seed(date_str: String) -> int:
	# Deterministic positive 64-bit-ish seed from YYYY-MM-DD
	var h: int = 2166136261
	for i in range(date_str.length()):
		h = (h ^ date_str.unicode_at(i)) * 16777619
		h = h & 0x7FFFFFFF
	if h == 0:
		h = 133742
	return h


static func _generate_full_grid(is_x: bool, rng: RandomNumberGenerator) -> Array[int]:
	for _attempt in range(12):
		var grid: Array[int] = []
		grid.resize(81)
		grid.fill(0)

		var row_m: Array[int] = []
		var col_m: Array[int] = []
		var box_m: Array[int] = []
		row_m.resize(9)
		col_m.resize(9)
		box_m.resize(9)
		row_m.fill(0)
		col_m.fill(0)
		box_m.fill(0)
		var diag1_m: int = 0
		var diag2_m: int = 0

		var state := {"nodes": 0, "limit": 6000}
		if _fill_recursive(grid, row_m, col_m, box_m, diag1_m, diag2_m, is_x, rng, state):
			return grid

	# Fallback verified X-Sudoku grid (valid for both Classic and Diagonal X)
	var fallback: Array[int] = [
		1,2,3,4,5,6,7,8,9,
		4,5,6,7,8,9,1,2,3,
		7,8,9,1,2,3,4,5,6,
		2,1,4,3,6,5,8,9,7,
		3,6,8,9,7,2,5,1,4,
		5,9,7,8,1,4,6,3,2,
		9,4,1,6,3,8,2,7,5,
		8,3,2,5,4,7,9,6,1,
		6,7,5,2,9,1,3,4,8
	]
	return fallback


static func _fill_recursive(
	grid: Array[int],
	row_m: Array[int],
	col_m: Array[int],
	box_m: Array[int],
	diag1_m: int,
	diag2_m: int,
	is_x: bool,
	rng: RandomNumberGenerator,
	state: Dictionary
) -> bool:
	state["nodes"] = int(state["nodes"]) + 1
	if int(state["nodes"]) > int(state["limit"]):
		return false

	var best_idx: int = -1
	var best_mask: int = 0
	var best_count: int = 10

	for idx in range(81):
		if grid[idx] != 0:
			continue
		var r: int = int(idx / 9.0)
		var c: int = idx % 9
		var b: int = int(r / 3.0) * 3 + int(c / 3.0)
		var used: int = row_m[r] | col_m[c] | box_m[b]
		if is_x:
			if r == c:
				used |= diag1_m
			if r + c == 8:
				used |= diag2_m
		var cand: int = FULL_MASK & ~used
		if cand == 0:
			return false
		var cnt: int = _popcount(cand)
		if cnt < best_count:
			best_count = cnt
			best_idx = idx
			best_mask = cand
			if cnt == 1:
				break

	if best_idx == -1:
		return true

	var digits: Array[int] = []
	for d in range(1, 10):
		if (best_mask & (1 << d)) != 0:
			digits.append(d)
	_shuffle_int_array(digits, rng)

	var best_r: int = int(best_idx / 9.0)
	var best_c: int = best_idx % 9
	var best_b: int = int(best_r / 3.0) * 3 + int(best_c / 3.0)

	for d in digits:
		var bit: int = 1 << d
		grid[best_idx] = d
		row_m[best_r] |= bit
		col_m[best_c] |= bit
		box_m[best_b] |= bit
		var nd1: int = diag1_m | bit if (is_x and best_r == best_c) else diag1_m
		var nd2: int = diag2_m | bit if (is_x and best_r + best_c == 8) else diag2_m

		if _fill_recursive(grid, row_m, col_m, box_m, nd1, nd2, is_x, rng, state):
			return true

		grid[best_idx] = 0
		row_m[best_r] &= ~bit
		col_m[best_c] &= ~bit
		box_m[best_b] &= ~bit

	return false


static func count_solutions(board: Array[int], is_x: bool, limit: int = 2) -> int:
	var grid: Array[int] = board.duplicate()
	var row_m: Array[int] = []
	var col_m: Array[int] = []
	var box_m: Array[int] = []
	row_m.resize(9)
	col_m.resize(9)
	box_m.resize(9)
	row_m.fill(0)
	col_m.fill(0)
	box_m.fill(0)
	var diag1_m: int = 0
	var diag2_m: int = 0

	for idx in range(81):
		var v: int = grid[idx]
		if v == 0:
			continue
		var r: int = int(idx / 9.0)
		var c: int = idx % 9
		var b: int = int(r / 3.0) * 3 + int(c / 3.0)
		var bit: int = 1 << v
		if (row_m[r] & bit) != 0 or (col_m[c] & bit) != 0 or (box_m[b] & bit) != 0:
			return 0
		if is_x:
			if r == c and (diag1_m & bit) != 0:
				return 0
			if r + c == 8 and (diag2_m & bit) != 0:
				return 0
		row_m[r] |= bit
		col_m[c] |= bit
		box_m[b] |= bit
		if is_x:
			if r == c:
				diag1_m |= bit
			if r + c == 8:
				diag2_m |= bit

	return _count_recursive(grid, row_m, col_m, box_m, diag1_m, diag2_m, is_x, limit)


static func _count_recursive(
	grid: Array[int],
	row_m: Array[int],
	col_m: Array[int],
	box_m: Array[int],
	diag1_m: int,
	diag2_m: int,
	is_x: bool,
	limit: int
) -> int:
	var best_idx: int = -1
	var best_mask: int = 0
	var best_count: int = 10

	for idx in range(81):
		if grid[idx] != 0:
			continue
		var r: int = int(idx / 9.0)
		var c: int = idx % 9
		var b: int = int(r / 3.0) * 3 + int(c / 3.0)
		var used: int = row_m[r] | col_m[c] | box_m[b]
		if is_x:
			if r == c:
				used |= diag1_m
			if r + c == 8:
				used |= diag2_m
		var cand: int = FULL_MASK & ~used
		if cand == 0:
			return 0
		var cnt: int = _popcount(cand)
		if cnt < best_count:
			best_count = cnt
			best_idx = idx
			best_mask = cand
			if cnt == 1:
				break

	if best_idx == -1:
		return 1

	var best_r: int = int(best_idx / 9.0)
	var best_c: int = best_idx % 9
	var best_b: int = int(best_r / 3.0) * 3 + int(best_c / 3.0)
	var total: int = 0

	for d in range(1, 10):
		var bit: int = 1 << d
		if (best_mask & bit) == 0:
			continue
		grid[best_idx] = d
		row_m[best_r] |= bit
		col_m[best_c] |= bit
		box_m[best_b] |= bit
		var nd1: int = diag1_m | bit if (is_x and best_r == best_c) else diag1_m
		var nd2: int = diag2_m | bit if (is_x and best_r + best_c == 8) else diag2_m

		total += _count_recursive(grid, row_m, col_m, box_m, nd1, nd2, is_x, limit - total)

		grid[best_idx] = 0
		row_m[best_r] &= ~bit
		col_m[best_c] &= ~bit
		box_m[best_b] &= ~bit

		if total >= limit:
			return total

	return total


static func get_candidates_mask(board: Array[int], idx: int, is_x: bool) -> int:
	if board[idx] != 0:
		return 0
	var r: int = int(idx / 9.0)
	var c: int = idx % 9
	var b: int = int(r / 3.0) * 3 + int(c / 3.0)
	var used: int = 0
	for i in range(9):
		var vr: int = board[r * 9 + i]
		if vr != 0:
			used |= (1 << vr)
		var vc: int = board[i * 9 + c]
		if vc != 0:
			used |= (1 << vc)
	var br: int = int(b / 3.0) * 3
	var bc: int = (b % 3) * 3
	for dr in range(3):
		for dc in range(3):
			var vb: int = board[(br + dr) * 9 + (bc + dc)]
			if vb != 0:
				used |= (1 << vb)
	if is_x:
		if r == c:
			for i in range(9):
				var vd1: int = board[i * 9 + i]
				if vd1 != 0:
					used |= (1 << vd1)
		if r + c == 8:
			for i in range(9):
				var vd2: int = board[i * 9 + (8 - i)]
				if vd2 != 0:
					used |= (1 << vd2)
	return FULL_MASK & ~used


static func get_conflicts(board: Array[int], is_x: bool) -> Array[bool]:
	var conflicts: Array[bool] = []
	conflicts.resize(81)
	conflicts.fill(false)

	for i in range(81):
		var v: int = board[i]
		if v == 0:
			continue
		var r: int = int(i / 9.0)
		var c: int = i % 9
		var b: int = int(r / 3.0) * 3 + int(c / 3.0)
		for j in range(i + 1, 81):
			if board[j] != v:
				continue
			var r2: int = int(j / 9.0)
			var c2: int = j % 9
			var b2: int = int(r2 / 3.0) * 3 + int(c2 / 3.0)
			var is_peer: bool = (r == r2) or (c == c2) or (b == b2)
			if is_x and not is_peer:
				if (r == c and r2 == c2) or (r + c == 8 and r2 + c2 == 8):
					is_peer = true
			if is_peer:
				conflicts[i] = true
				conflicts[j] = true

	return conflicts


static func are_peers(idx_a: int, idx_b: int, is_x: bool) -> bool:
	if idx_a == idx_b:
		return false
	var r1: int = int(idx_a / 9.0)
	var c1: int = idx_a % 9
	var r2: int = int(idx_b / 9.0)
	var c2: int = idx_b % 9
	if r1 == r2 or c1 == c2:
		return true
	if int(r1 / 3.0) == int(r2 / 3.0) and int(c1 / 3.0) == int(c2 / 3.0):
		return true
	if is_x:
		if r1 == c1 and r2 == c2:
			return true
		if r1 + c1 == 8 and r2 + c2 == 8:
			return true
	return false


static func get_completed_units(board: Array[int], is_x: bool) -> Dictionary:
	var rows: Array[int] = []
	var cols: Array[int] = []
	var boxes: Array[int] = []
	var diags: Array[int] = []

	for r in range(9):
		var mask: int = 0
		for c in range(9):
			var v: int = board[r * 9 + c]
			if v != 0:
				mask |= (1 << v)
		if mask == FULL_MASK:
			rows.append(r)

	for c in range(9):
		var mask: int = 0
		for r in range(9):
			var v: int = board[r * 9 + c]
			if v != 0:
				mask |= (1 << v)
		if mask == FULL_MASK:
			cols.append(c)

	for b in range(9):
		var br: int = int(b / 3.0) * 3
		var bc: int = (b % 3) * 3
		var mask: int = 0
		for dr in range(3):
			for dc in range(3):
				var v: int = board[(br + dr) * 9 + (bc + dc)]
				if v != 0:
					mask |= (1 << v)
		if mask == FULL_MASK:
			boxes.append(b)

	if is_x:
		var d1_mask: int = 0
		var d2_mask: int = 0
		for i in range(9):
			var v1: int = board[i * 9 + i]
			if v1 != 0:
				d1_mask |= (1 << v1)
			var v2: int = board[i * 9 + (8 - i)]
			if v2 != 0:
				d2_mask |= (1 << v2)
		if d1_mask == FULL_MASK:
			diags.append(0)
		if d2_mask == FULL_MASK:
			diags.append(1)

	return {
		"rows": rows,
		"cols": cols,
		"boxes": boxes,
		"diags": diags,
	}


static func find_hint(board: Array[int], solution: Array[int], is_x: bool) -> Dictionary:
	# 1. Look for a Naked Single that matches solution
	var cand_masks: Array[int] = []
	cand_masks.resize(81)
	cand_masks.fill(0)

	for idx in range(81):
		if board[idx] == 0:
			var m: int = get_candidates_mask(board, idx, is_x)
			cand_masks[idx] = m
			if _popcount(m) == 1:
				var d: int = _first_digit(m)
				if d == solution[idx]:
					return {
						"idx": idx,
						"value": d,
						"reason": "Only %d fits in this cell" % d,
					}

	# 2. Look for Hidden Single in Box, Row, Col, or Diagonal
	for b in range(9):
		var br: int = int(b / 3.0) * 3
		var bc: int = (b % 3) * 3
		var cells: Array[int] = []
		for dr in range(3):
			for dc in range(3):
				cells.append((br + dr) * 9 + (bc + dc))
		var h: Dictionary = _find_hidden_in_unit(cells, cand_masks, solution, "box")
		if not h.is_empty():
			return h

	for r in range(9):
		var cells: Array[int] = []
		for c in range(9):
			cells.append(r * 9 + c)
		var h: Dictionary = _find_hidden_in_unit(cells, cand_masks, solution, "row")
		if not h.is_empty():
			return h

	for c in range(9):
		var cells: Array[int] = []
		for r in range(9):
			cells.append(r * 9 + c)
		var h: Dictionary = _find_hidden_in_unit(cells, cand_masks, solution, "column")
		if not h.is_empty():
			return h

	if is_x:
		var d1: Array[int] = []
		var d2: Array[int] = []
		for i in range(9):
			d1.append(i * 9 + i)
			d2.append(i * 9 + (8 - i))
		var h1: Dictionary = _find_hidden_in_unit(d1, cand_masks, solution, "diagonal")
		if not h1.is_empty():
			return h1
		var h2: Dictionary = _find_hidden_in_unit(d2, cand_masks, solution, "diagonal")
		if not h2.is_empty():
			return h2

	# 3. Fallback: pick empty cell with fewest candidates (or first empty/wrong)
	var best_idx: int = -1
	var best_cnt: int = 10
	for idx in range(81):
		if board[idx] == 0:
			var cnt: int = _popcount(cand_masks[idx])
			if cnt > 0 and cnt < best_cnt:
				best_cnt = cnt
				best_idx = idx
	if best_idx == -1:
		for idx in range(81):
			if board[idx] != solution[idx]:
				best_idx = idx
				break

	if best_idx != -1:
		var val: int = solution[best_idx]
		return {
			"idx": best_idx,
			"value": val,
			"reason": "Revealed %d for you" % val,
		}

	return {}


static func _find_hidden_in_unit(
	cells: Array[int],
	cand_masks: Array[int],
	solution: Array[int],
	unit_name: String
) -> Dictionary:
	for d in range(1, 10):
		var bit: int = 1 << d
		var spot: int = -1
		var count: int = 0
		for idx in cells:
			if (cand_masks[idx] & bit) != 0:
				spot = idx
				count += 1
				if count > 1:
					break
		if count == 1 and spot != -1 and solution[spot] == d:
			return {
				"idx": spot,
				"value": d,
				"reason": "Only spot for %d in this %s" % [d, unit_name],
			}
	return {}


static func is_board_solved(board: Array[int], solution: Array[int]) -> bool:
	for i in range(81):
		if board[i] != solution[i]:
			return false
	return true


static func _popcount(mask: int) -> int:
	var c: int = 0
	var m: int = mask
	while m != 0:
		m &= (m - 1)
		c += 1
	return c


static func _first_digit(mask: int) -> int:
	for d in range(1, 10):
		if (mask & (1 << d)) != 0:
			return d
	return 0


static func _shuffle_int_array(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
