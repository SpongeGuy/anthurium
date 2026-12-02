class_name MenuPopupElement extends Control

var popup: MenuPopup
var started: bool = false

func _ready() -> void:
	visible = false
	var p: Node = get_parent()
	while p and not p is MenuPopup:
		p = p.get_parent()
	popup = p
	if popup:
		popup.start_popup.connect(_on_start_popup)
		popup.exit_started.connect(func() -> void: visible = false)


## override in scripted elements (rolling scores, typewriter text, etc)
## because they extend MenuPopupElement they stay idle until this runs
func _on_start_popup() -> void:
	visible = true
	started = true


