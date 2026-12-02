class_name MenuPopup extends Control

signal spawned
signal start_popup # elements and scrited nodes engage on this
signal exit_started


var container: MenuPopupContainer

func _ready() -> void:
	container = _find_container(self)

func _find_container(n: Node) -> MenuPopupContainer:
	for c in n.get_children():
		if c is MenuPopupContainer:
			return c
		var found: MenuPopupContainer = _find_container(c)
		if found:
			return found
	return null

## call after adding this to the tree.
func enter() -> void:
	_center_on_screen()
	spawned.emit()
	if container:
		container.finished_animating_in.connect(start_popup.emit, CONNECT_ONE_SHOT)
		container.enter()
	else:
		start_popup.emit()

func exit() -> void:
	exit_started.emit()
	if container:
		container.exit() # frees this popup when its exit animation ends
	else:
		queue_free()
	
func _center_on_screen() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT, true) # keep offsets
	position = ((get_viewport_rect().size - size) * 0.5).floor()
