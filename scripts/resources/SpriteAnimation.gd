extends Resource
class_name SpriteAnimation

## ["name", ["row": int, "frames": int, "speed": float, "loop": true]]
@export var name: StringName = ""
@export var row: int = 0
@export var column: int = 0
@export var frames: int = 1
@export var speed: float = 1.0
## if > 0, pick an fps between speed and speed_max.
@export var speed_max: float = 0.0

## random start frame range (from frame 0), use with loop = true
@export var start_frame_min: int = 0
@export var start_frame_max: int = 0

@export var loop: bool = true
@export var scales_with_speed: bool = false
