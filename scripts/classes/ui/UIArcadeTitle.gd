class_name UIArcadeTitle extends Control

@export var speed: float = 15

@export var _top: Panel
@export var _bottom: Panel
var _top_target: Vector2
var _bottom_target: Vector2
var _top_hidden: Vector2
var _bottom_hidden: Vector2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_hidden = Vector2(0, -_top.size.y)
	_bottom_hidden = Vector2(0, _bottom.size.y)
	for p: Panel in [_top, _bottom]:
		p.offset_transform_enabled = true
	_top.offset_transform_position = _top_hidden
	_bottom.offset_transform_position = _bottom_hidden
	_top_target = _top_hidden
	_bottom_target = _bottom_hidden

func _process(delta: float) -> void:
	var weight: float = 1.0 - exp(-speed * delta)
	_top.offset_transform_position = _top.offset_transform_position.lerp(_top_target, weight)
	_bottom.offset_transform_position = _bottom.offset_transform_position.lerp(_bottom_target, weight)

func appear() -> void:
	_top_target = Vector2.ZERO
	_bottom_target = Vector2.ZERO

func disappear() -> void:
	_top_target = _top_hidden
	_bottom_target = _bottom_hidden
