extends MenuPopupElement

## GhostPopupElement

@export var ghost_entity: Entity
@export var label: Label
var ghost_values: Array[int] = []

var timer_length: float = 0.65
var _timer: float = 0

var ghost_component: GhostComponent
var _index: int = -1

## override in scripted elements (rolling scores, typewriter text, etc)
## because they extend MenuPopupElement they stay idle until this runs
func _on_start_popup() -> void:
	super._on_start_popup()
	ghost_component = ghost_entity.get_component(GhostComponent)
	ghost_values = ghost_component.ghost_resource.upgrade_thresholds


func _process(delta: float) -> void:
	if not started:
		return

	if _timer <= 0:
		_index += 1
		if _index >= ghost_values.size():
			_index = 0
		_timer = timer_length
		ghost_component.set_ghost_points(ghost_values[_index] + 1)
		label.text = "x%d" % ghost_values[_index]

	_timer -= delta

