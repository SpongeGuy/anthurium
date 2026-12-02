class_name InitialsEntry extends Control

## arcade style initials picker

## layout, left to right
## [CONFIRMED INITIALS], [ENTER SLOT], [NOT YET CONFIRMED INITIALS]
## does not read [Input] directly itself, [PlayerManager] routes pad/keyboard input in by calling
## [method handle_input] (up/down/left/right/action_primary/action_secondary)
## and [method confirm] (start)

## player pressed start with a non-empty name
signal submitted(player_name: String)

const CHARSET: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890 "
const SPACE: int = 36 # index of trailing space in CHARSET
const MAX_LENGTH: int = 7
const REACH: int = 3 # column labels each side of center

@export var slot_pitch: float = 10
@export var row_pitch: float = 9
@export var group_gap: float = 4 ## extra space between [left] [entry] [right]
@export var join_speed: float = 10 ## lerp speed of an initial joining its new group
@export var scroll_speed: float = 22
@export var alpha_falloff: float = 0.4

var _chars: Array[int] = [] # CHARSET index per slot
var _visited: Array[bool] = [] # has slot ever been focused?
var _cursor: int = 0
var _scroll: float = 0.0 # rows the column is still travelling (lerps to 0)
var _slot_x: Array[float] = [] # current (lerping) x of each slot
var _slot_labels: Array[Label] = []
var _column_labels: Array[Label] = [] # index = k + REACH

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if theme == null:
		theme = load("uid://b2empc2km5ixh") # eighties-arcade.tres
	custom_minimum_size = Vector2(MAX_LENGTH * slot_pitch + 2.0 * group_gap, (REACH * 2 - 1) * row_pitch)

	for i in MAX_LENGTH:
		_slot_labels.append(_make_label())
		_slot_x.append(0.0)
	
	for k in range(-REACH, REACH + 1):
		_column_labels.append(_make_label())
	reset()


func _process(delta: float) -> void:
	var join_weight: float = 1.0 - exp(-join_speed * delta)
	for i in MAX_LENGTH:
		var target: float = _target_x(i)
		_slot_x[i] = lerpf(_slot_x[i], target, join_weight)
		if absf(_slot_x[i] - target) < 0.05:
			_slot_x[i] = target
	if _scroll != 0.0:
		_scroll = lerpf(_scroll, 0, 1 - exp(-scroll_speed * delta))
		if absf(_scroll) < 0.01:
			_scroll = 0
	_layout()

## back to fresh, empty entry with slot 0 focusing "A"
func reset() -> void:
	_chars.clear()
	_visited.clear()
	for i in MAX_LENGTH:
		_chars.append(SPACE)
		_visited.append(false)
	_focus_slot(0)
	for i in MAX_LENGTH:
		_slot_x[i] = _target_x(i)
	_layout()

func handle_input(action: StringName) -> void:
	match action:
		&"up": _spin(1)
		&"down": _spin(-1)
		&"right", &"action_primary": advance()
		&"left", &"action_secondary": back()

func advance() -> void:
	if _cursor < MAX_LENGTH - 1:
		_focus_slot(_cursor + 1)

func back() -> void:
	if _cursor > 0:
		_focus_slot(_cursor - 1)


## start button
## enters the name into records
## whitespace on leading and trailing ends are culled
func confirm() -> void:
	var entered: String = get_entered_name()
	if entered != "":
		submitted.emit(entered)

func get_entered_name() -> String:
	var s: String = ""
	for i in MAX_LENGTH:
		s += CHARSET[_chars[i]]
	return s.strip_edges()


# ----------------------------------------------------------------------
# internals
# ----------------------------------------------------------------------

func _make_label() -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(slot_pitch, row_pitch)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## A never-visited slot snaps to "A"; a revisited one snaps to whatever it held.
func _focus_slot(i: int) -> void:
	_cursor = i
	if not _visited[i]:
		_chars[i] = 0
		_visited[i] = true
	_scroll = 0.0


func _spin(dir: int) -> void:
	_chars[_cursor] = posmod(_chars[_cursor] + dir, CHARSET.length())
	_scroll = clampf(_scroll + dir, -2.0, 2.0) # new center starts a row away and slides in
	_layout()

func _target_x(i: int) -> float:
	var group: int = 0 if i < _cursor else (1 if i == _cursor else 2)
	return i * slot_pitch + group * group_gap

func _layout() -> void:
	var center_y: float = (REACH - 1) * row_pitch # center row, in pixels from the top

	for i in MAX_LENGTH:
		var l: Label = _slot_labels[i]
		l.visible = i != _cursor
		l.text = CHARSET[_chars[i]]
		l.position = Vector2(_slot_x[i], center_y)

	var settle: float = 1
	if group_gap > 0:
		settle = 1 - clampf(absf(_slot_x[_cursor] - _target_x(_cursor))/ group_gap, 0, 1) 
	for idx in _column_labels.size():
		var k: int = idx - REACH
		var l: Label = _column_labels[idx]
		var d: float = k + _scroll
		l.text = CHARSET[posmod(_chars[_cursor] + k, CHARSET.length())]
		l.position = Vector2(_slot_x [_cursor], center_y + d * row_pitch)
		var a: float = clampf(1.0 - absf(d) * alpha_falloff, 0, 1)
		l.modulate.a = a if k == 0 else a * settle
