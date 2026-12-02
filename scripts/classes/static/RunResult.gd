class_name RunResult

## built partially by [PlayerManager] when a player dies, sent to GameInterface to finish

var slot: int = 0
var character: StringName = &""
var score: int = 0
var cause: String = ""
var death_position: Vector2 = Vector2.ZERO

# GAME INTERFACE
var level: int = 0
var time: float = 0
var run_seed: int = 0
