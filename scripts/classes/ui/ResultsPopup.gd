class_name ResultsPopup extends Control

## DEATH POPUP FOR HIGH SCORE

## create this and put it in UI layer so it doesn't interrput when level change

## spawns at screen position of death and stays there
## if another popup is already on that spot it slides to the nearest free spot instead
## input is routed by wheover owns it



## player submitted a name or popup was destroyed
signal dismissed(slot: int)

## keeps the popup this far from the screen edge
@export var screen_margin: float = 4.0
## lerp speed when sliding out of another's wayo
@export var move_speed: float = 8.0
## nudges "killed by" label inside the popup, (0, 0) puts it on the entry's top row
@export var cause_offset: Vector2 = Vector2.ZERO

## space kept between popups
@export var avoid_gap: float = 4.0





var result: RunResult

var _anchor_world: Vector2
static var _next_serial: int = 0
var _serial: int = 0 ## spawn order; only later popup moves out of way
var _base: Vector2 ## where the player died, clamped onscreen
var _target: Vector2 ## where this popup is headed (_base unelss there's another popup in teh way)
var _placed: bool = false
var _closing: bool = false
var _cause: Label
var _entry: InitialsEntry

func setup(r: RunResult) -> void:
	result = r
	_anchor_world = r.death_position

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_serial = _next_serial
	_next_serial += 1
	add_to_group(&"results_popups")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("uid://b2empc2km5ixh")

	# children placed by hand (no container)
	var cause_text: String = _cause_text()
	if cause_text != "":
		_cause = Label.new()
		_cause.text = cause_text
		_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cause.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cause)
	
	_entry = InitialsEntry.new()
	_entry.submitted.connect(_on_submitted)
	add_child(_entry)

	var entry_size: Vector2 = _entry.custom_minimum_size
	var cause_size: Vector2 = _cause.get_minimum_size() if _cause else Vector2.ZERO
	size = Vector2(maxf(entry_size.x, cause_size.x), entry_size.y)
	_entry.position = Vector2((size.x - entry_size.x) * 0.5, 0)
	if _cause:
		_cause.size = Vector2(size.x, cause_size.y)
		_cause.position = cause_offset

	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)

func _process(delta: float) -> void:
	if not _placed:
		_place_at_death()
		return
	_target = _find_free_spot()
	position = position.lerp(_target, 1.0 - exp(-move_speed * delta))

func handle_input(action: StringName) -> void:
	if not _closing:
		_entry.handle_input(action)

func confirm() -> void:
	if not _closing:
		_entry.confirm()

## closes without saving (player left, timed out) still emits dismissed
func dismiss() -> void:
	_close()

func _on_submitted(player_name: String) -> void:
	if _closing:
		return
	Leaderboard.submit({
		"name": player_name,
		"score": result.score,
		"character": String(result.character),
		"level": result.level,
		"time": result.time,
		})
	_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	dismissed.emit(result.slot)
	var t: Tween = create_tween()
	t.tween_property(self, "modulate:a", 0, .3)
	t.tween_callback(queue_free)

func _place_at_death() -> void:
	var death: Vector2 = get_viewport().get_canvas_transform() * _anchor_world
	_base = _clamp_on_screen(death - size * 0.5)
	_target = _base
	position = _base
	_placed = true

func _clamp_on_screen(p: Vector2) -> Vector2:
	var lo: Vector2 = Vector2(screen_margin, screen_margin)
	var hi: Vector2 = (get_viewport_rect().size - size - lo).max(lo)
	return p.clamp(lo, hi)

func _find_free_spot() -> Vector2:
	var step: Vector2 = size + Vector2(avoid_gap, avoid_gap)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for k in range(1, 4):
		offsets.append(Vector2(0, step.y * k))
		offsets.append(Vector2(0, -step.y * k))
		offsets.append(Vector2(step.x * k, 0))
		offsets.append(Vector2(-step.x * k, 0))
	for o: Vector2 in offsets:
		var p: Vector2 = _clamp_on_screen(_base + o)
		if not _overlaps_earlier_popup(Rect2(p, size)):
			return p
	return _base

func _overlaps_earlier_popup(r: Rect2) -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"results_popups"):
		var other: ResultsPopup = n as ResultsPopup
		if other == null or other == self or other._serial > _serial or other._closing:
			continue
		if r.intersects(Rect2(other._target, other.size).grow(avoid_gap * 0.5)):
			return true
	return false


func _cause_text() -> String:
	match result.cause:
		"": return ""
		"Starvation": return "starved"
		_: return "killed by %s" % result.cause
