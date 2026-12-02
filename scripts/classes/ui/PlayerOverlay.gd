class_name PlayerOverlay extends Node2D
## World-space clues attached to a player entity:
##  - a blinking arrow above the head, tinted with the player's color
##  - a ring of hearts around the entity that appears when health changes, then fades
## Attached by UiController when PlayerManager binds an entity to a slot.

# Both textures should be white so they can be tinted. Heart bottom should face down in the image.
const ARROW_TEXTURE: Texture2D = preload("uid://cxugdwwpu6n8p") # continue_arrow.png
const HEART_TEXTURE: Texture2D = preload("uid://qs7flg2ehke2") # white_heart.png
const HEART_FULL: Color = Color(1.0, 0.23, 0.31)
const HEART_EMPTY: Color = Color(0.3, 0.3, 0.36)


const LABEL_THEME: Theme = preload("uid://bvh1budw06kq6")

@export var radius: float = 10.0
@export var arrow_gap: float = 5.0 ## extra distance above the heart ring
@export var label_gap: float = 2.0 ## px between the arrow's p-number
@export var blink_interval: float = 0.35
@export var heart_show_time: float = 1.6
@export var heart_fade_time: float = 0.4

@export var cooldown_show_time: float = 2
@export var cooldown_fade_time: float = 0.4
@export var cooldown_shake_time: float = 0.3
@export var cooldown_shake_amount: float = 3.0

class CooldownTimer extends RefCounted:
	var label: Label
	var ability: Ability
	var base: Vector2
	var show_left: float = 0
	var shake_left: float = 0


var slot: int = 0
var color: Color = Color.WHITE

var _entity: Entity
var _health: HealthComponent
var _center: Vector2 ## the entity's visual position, which everything is placed around
var _arrow: Node2D ## blinking group
var _arrow_sprite: Sprite2D
var _label: Label
var _hearts: Node2D ## parent of the heart sprites; its alpha handles the fade
var _heart_count: int = 0
var _last_health: int = -1
var _blink_t: float = 0.0
var _heart_t: float = 0.0

var _ability_manager: AbilityManager
var _cd_timer: CooldownTimer




## Adds (or re-colors) the overlay on [param entity]. Safe to call on every bind: players carried
## between levels keep their existing overlay.
static func attach(entity: Entity, slot: int) -> PlayerOverlay:
	var overlay: PlayerOverlay = entity.get_node_or_null("PlayerOverlay") as PlayerOverlay
	if overlay == null:
		overlay = PlayerOverlay.new()
		overlay.name = "PlayerOverlay"
		overlay.slot = slot
		overlay.color = PlayerPalette.color_for(slot)
		entity.add_child(overlay)
	else:
		overlay.slot = slot
		overlay.color = PlayerPalette.color_for(slot)
		overlay._refresh()
	return overlay


func _ready() -> void:
	_entity = get_parent() as Entity
	if _entity == null:
		queue_free()
		return
	z_index = 20
	_entity.register_z_node(self) # rides along with jumps
	_center = _entity.visual.position if _entity.visual else Vector2.ZERO

	_arrow = Node2D.new()
	_arrow.position = _center + Vector2.UP * (radius + arrow_gap)
	add_child(_arrow)

	_arrow_sprite = Sprite2D.new()
	_arrow_sprite.texture = ARROW_TEXTURE
	_arrow.add_child(_arrow_sprite)


	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.theme = LABEL_THEME
	add_child(_label)
	_refresh()

	_hearts = Node2D.new()
	_hearts.modulate.a = 0.0
	add_child(_hearts)

	_health = _entity.get_component(HealthComponent)
	if _health:
		_last_health = roundi(_health.health)
		_health.health_changed.connect(_on_health_changed)
	
	_ability_manager = _entity.get_component(AbilityManager)
	if _ability_manager:
		_ability_manager.ability_blocked_by_cooldown.connect(_on_ability_blocked)


func _process(delta: float) -> void:
	_blink_t += delta
	if _blink_t >= blink_interval:
		_blink_t = 0.0
		_arrow.visible = not _arrow.visible

	if _heart_t > 0.0:
		_heart_t -= delta
		_hearts.modulate.a = clampf(_heart_t / heart_fade_time, 0.0, 1.0)
	
	if _cd_timer:
		_update_cooldown_timer(_cd_timer, delta)

func _on_health_changed(value: float, max_value: float) -> void:
	var health: int = roundi(value)
	var max_health: int = roundi(max_value)
	if health == _last_health and max_health == _heart_count:
		return
	_last_health = health
	_update_hearts(health, max_health)
	_heart_t = heart_show_time


func _update_hearts(health: int, max_health: int) -> void:
	# rebuild the ring only when max health changes
	if max_health != _heart_count:
		_heart_count = max_health
		for old in _hearts.get_children():
			old.queue_free()
		for i in max_health:
			var angle: float = TAU * i / max_health
			var heart: Sprite2D = Sprite2D.new()
			heart.texture = HEART_TEXTURE
			heart.position = _center + Vector2.UP.rotated(angle) * radius
			heart.rotation = angle # its bottom now faces the entity
			_hearts.add_child(heart)

	# color is just "is this heart's index below current health"
	for i in _hearts.get_child_count():
		var heart: Sprite2D = _hearts.get_child(i)
		heart.modulate = HEART_FULL if i < health else HEART_EMPTY


func _refresh() -> void:
	_arrow_sprite.modulate = color
	_label.text = "P%d" % (slot + 1)
	_label.add_theme_color_override("font_color", color)
	var size: Vector2 = _label.get_minimum_size()
	_label.size = size
	var font: Font = _label.get_theme_font("font")
	var ascent: float = font.get_ascent(_label.get_theme_font_size("font_size"))
	
	var arrow_top: float = _arrow.position.y - ARROW_TEXTURE.get_height() * 0.5 - 1.0
	_label.position = Vector2(
		_arrow.position.x - size.x * 0.5,
		arrow_top - label_gap - ascent
		)



func _on_ability_blocked(_slot_index: int, ability: Ability) -> void:
	if _cd_timer == null:
		_cd_timer = CooldownTimer.new()
		_cd_timer.label = Label.new()
		_cd_timer.label.theme = LABEL_THEME
		_cd_timer.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cd_timer.label.add_theme_constant_override("outline_size", 4)
		_cd_timer.label.add_theme_color_override("font_outline_color", Color.BLACK)
		_cd_timer.label.add_theme_color_override("font_color", color)
		_cd_timer.label.visible = false
		_cd_timer.base = _center + Vector2(radius + 8.0, -6.0)
		add_child(_cd_timer.label)

	var t: CooldownTimer = _cd_timer
	var showing: bool = t.show_left > 0.0
	# shake when the timer first appears, or when it switches to a different ability
	t.shake_left = cooldown_shake_time
	if not showing or t.ability != ability:
		t.ability = ability
	t.show_left = cooldown_show_time + cooldown_fade_time


func _update_cooldown_timer(t: CooldownTimer, delta: float) -> void:
	if t.show_left <= 0.0:
		return
	t.show_left -= delta
	var remaining: float = t.ability.get_cooldown_remaining() if is_instance_valid(t.ability) else 0.0
	if remaining <= 0.0:
		t.show_left = minf(t.show_left, cooldown_fade_time)
	if t.show_left <= 0.0:
		t.label.visible = false
		return
	t.label.visible = true
	t.label.text = "%.1f" % remaining
	t.label.size = t.label.get_minimum_size()
	t.label.modulate.a = clampf(t.show_left / cooldown_fade_time, 0.0, 1.0)
	var shake: Vector2 = Vector2.ZERO
	if t.shake_left > 0.0:
		t.shake_left -= delta
		var k: float = clampf(t.shake_left / cooldown_shake_time, 0.0, 1.0)
		shake = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * cooldown_shake_amount * k
	t.label.position = t.base + shake
