class_name AnimatedSprite extends Sprite2D

@export var animation: SpriteAnimation

var _frame: Vector2 = Vector2(0, 0)
var _elapsed: float = 0.0

func set_animation(anim: SpriteAnimation) -> void:
	animation = anim
	_frame = Vector2(animation.column, animation.row)
	_elapsed = 0
	set_frame_coords(_frame)



func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= animation.speed:
		_elapsed = 0
		if _frame.x - animation.column >= animation.frames - 1:
			_frame = Vector2(animation.column, animation.row)
		else:
			_frame.x += 1
	
		set_frame_coords(_frame)
		
	
