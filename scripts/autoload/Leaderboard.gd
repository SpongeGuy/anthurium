extends Node

## autoload Leaderboard
## 
## two boards here!

enum Board {DAILY, ALL_TIME}
enum Mode {ARCADE, USER}

const SAVE_PATH: String = "user://scores.json"
const MAX_ENTRIES: int = 20
const SAVE_VERSION: int = 1

## ARCADE: empty boards start filled with preset scores shown below
## USER: boards start empty
var mode: Mode = Mode.USER

## placeholder arcade names
const PRESET_NAMES: Array[String] = [
	"FOCKS",
	"MAW",
	"DROOLER",
	"SHROOM",
	"WILLIAM",
	"ADAM",
	"JOE",
	"OLIVER",
	"AUSTIN",
	"ANT",
	"SPONGE",
	"JESTER",
	"BONE",
	"JUSTIN",
	"GNAWLFY",
	"AGENT",
	"RACHEL",
	"ALEX",
	"JACKSON",
	"IAN",
	]

const PRESET_DAILY_TOP: int = 15000
const PRESET_DAILY_STEP: int = 200
const PRESET_ALL_TIME_TOP: int = 50000
const PRESET_ALL_TIME_STEP: int = 800

var _daily: Array[Dictionary] = []
var _all_time: Array[Dictionary] = []
var _daily_date: int = 0

func _ready() -> void:
	_load()
	_ensure_daily_current()

# ---------------- public api ---------------------------------------------

# func board_for_seed(seed_value: int) -> Board:
# 	return Board.DAILY if seed_value == GameInterface.daily_seed() else Board.ALL_TIME

## where [param score] would land (0 = first place), or -1 if it doesnt make the board
## a score only qualifies by being greater than the current bottom entry
## ties go below existing entries, and 0 never qualifies
func get_rank(score: int, board: Board = Board.ALL_TIME) -> int:
	if score <= 0:
		return -1
	_ensure_daily_current()
	var entries: Array[Dictionary] = _board(board)
	var rank: int = 0
	for e: Dictionary in entries:
		if score > e.score:
			break
		rank += 1
	return rank if rank < MAX_ENTRIES else -1

func qualifies(score: int, board: Board = Board.ALL_TIME) -> bool:
	return get_rank(score, board) >= 0


## inserts [param entry]
## trims to [constant MAX_ENTRIES] and saves
## returns tha final rank, or -1 if it no longer qualifies
func submit(entry: Dictionary, board: Board = Board.ALL_TIME) -> int:
	var clean: Dictionary = _sanitize(entry)
	var rank: int = get_rank(clean.score, board)
	if rank < 0:
		return -1
	var entries: Array[Dictionary] = _board(board)
	entries.insert(rank, clean)
	entries.resize(mini(entries.size(), MAX_ENTRIES))
	_save()
	return rank

func get_rows(board: Board) -> Array[Dictionary]:
	_ensure_daily_current()
	var rows: Array[Dictionary] = _board(board).duplicate()
	while rows.size() < MAX_ENTRIES:
		rows.append({"name": "", "score": 0, "blank": true})
	return rows


# ------------------ internals --------------------------------------------------------

func _board(board: Board) -> Array[Dictionary]:
	return _daily if board == Board.DAILY else _all_time

func _ensure_daily_current() -> void:
	var today: int = GameInterface.daily_seed()
	if _daily_date == today:
		return
	_daily_date = today
	_daily = _with_presets([], Board.DAILY)
	_save()

func _make_presets(board: Board) -> Array[Dictionary]:
	var top: int = PRESET_DAILY_TOP if board == Board.DAILY else PRESET_ALL_TIME_TOP
	var step: int = PRESET_DAILY_STEP if board == Board.DAILY else PRESET_ALL_TIME_STEP
	var out: Array[Dictionary] = []
	for i in mini(MAX_ENTRIES, PRESET_NAMES.size()):
		out.append({"name": PRESET_NAMES[i], "score": top - i * step, "character": "", "level": 0, "time": 0.0, "preset": true})
	return out

func _sanitize(e: Dictionary) -> Dictionary:
	return {
		"name": String(e.get("name", "")).strip_edges(false, true),
		"score": int(e.get("score", 0)),
		"character": String(e.get("character", "")),
		"level": int(e.get("level", 0)),
		"time": float(e.get("time", 0.0)),
		}

func _parse_entries(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in raw:
			if not item is Dictionary:
				continue
			var d: Dictionary = item
			# presets are never loaded from disk, older saves stored them without the flag
			# those rows are the only ones with no character, no level and no time
			if d.get("preset", false) or (String(d.get("character", "")) == "" and int(d.get("level", 0)) == 0 and float(d.get("time", 0.0)) == 0.0):
				continue
			out.append(_sanitize(d))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score) # stable enough; keeps file order on ties
	out.resize(mini(out.size(), MAX_ENTRIES))
	return out


func _load() -> void:
	var data: Variant = null
	if FileAccess.file_exists(SAVE_PATH):
		var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			data = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		var daily: Dictionary = data.get("daily", {})
		var all_time: Dictionary = data.get("all_time", {})
		_daily_date = int(daily.get("date", 0))
		_daily = _parse_entries(daily.get("entries", []))
		_all_time = _parse_entries(all_time.get("entries", []))
	else:
		_daily_date = 0
		_daily = []
		_all_time = []
		if FileAccess.file_exists(SAVE_PATH):
			push_warning("Leaderboard: %s was unreadable, starting fresh." % SAVE_PATH)
	_all_time = _with_presets(_all_time, Board.ALL_TIME)
	_daily = _with_presets(_daily, Board.DAILY)

func _save() -> void:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"daily": {"date": _daily_date, "entries": _real_only(_daily)},
		"all_time": {"entries": _real_only(_all_time)},
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		push_warning("Leaderboard: could not write %s (error %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data, "\t"))


func _with_presets(real: Array, board: Board) -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for e: Dictionary in real:
		merged.append(e)
	if mode == Mode.ARCADE:
		merged.append_array(_make_presets(board))
		merged.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	merged.resize(mini(merged.size(), MAX_ENTRIES))
	return merged

func _real_only(entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in entries:
		if not e.get("preset", false):
			out.append(e)
	return out
