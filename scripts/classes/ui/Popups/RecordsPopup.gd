class_name RecordsPopup extends MenuPopup

## MenuPopup showing a Leaderboard board as name/score tables

@export var show_daily: bool = false ## daily board / all-time board
@export var title: String = "Records"
@export var rows_shown: int = 14
@export var first_row: int = 0

@export var names_container: VBoxContainer
@export var scores_container: VBoxContainer

func _ready() -> void:
	super()
	
	for box: VBoxContainer in [names_container, scores_container]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	
	var board: Leaderboard.Board = Leaderboard.Board.DAILY if show_daily else Leaderboard.Board.ALL_TIME
	var rows: Array = Leaderboard.get_rows(board).slice(first_row, first_row + rows_shown)
	for r: Dictionary in rows:
		var blank: bool = r.get("blank", false)
		names_container.add_child(_make_label(r.name, false))
		scores_container.add_child(_make_label("" if blank else str(r.score), true))

func _make_label(text: String, align_right: bool) -> Label:
	var l: Label = Label.new()
	l.text = text
	if align_right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
