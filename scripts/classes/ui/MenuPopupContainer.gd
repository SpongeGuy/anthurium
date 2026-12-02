class_name MenuPopupContainer extends PanelContainer

signal finished_animating_in
signal finished_animating_out

@export var animate: bool = true
@export var animate_time: float = 0.4

const MIN_SCALE: Vector2 = Vector2(0.001, 0.001) # exactly 0 makes transformation break


func _ready() -> void:
	clip_contents = false
	



func enter() -> void:
	# size set in inspector is the final size! elements are hidden so they dont look weird when the box is animating

	pivot_offset = size * 0.5
	if not animate:
		scale = Vector2.ONE
		finished_animating_in.emit()
		return
	scale = MIN_SCALE
	var t: Tween = create_tween()
	t.tween_property(self, "scale", Vector2.ONE, animate_time)
	t.finished.connect(finished_animating_in.emit)


func exit() -> void:
	if animate:
		pivot_offset = size * 0.5
		var t: Tween = create_tween()
		t.tween_property(self, "scale", MIN_SCALE, animate_time)
		await t.finished

	finished_animating_out.emit()
	var p: Node = get_parent()
	while p and not p is MenuPopup:
		p = p.get_parent()
	(p if p else self).queue_free()
