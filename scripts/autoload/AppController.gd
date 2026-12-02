extends Node
# autoload AppController, highest level of control over the application

var logo_scenes: Array[PackedScene] = [
	load("uid://cs4i88vmrey4p")
]

var logo_voices: Array[VoiceProfile] = [
	load("uid://xfogely1wm48")
]


# menu popups
var popups: Array[PackedScene] = [
		null,
		load("uid://cta16awq8gc0c"), # Instructions.tscn
		load("uid://cnc8rkqof4beg"), # DailyRecords.tscn
	] # fill with MenuPopup scenes
var popup_times: Array[float] = [
		10,
		15,
		5,
	] # seconds per entry, same index as popups
var _popup_index: int = -1
var _popup_display_timer: float = 0
var _current_popup: MenuPopup
var _advancing: bool = false
var _carousel_epoch: int = 0 # bumped on reset so a stale await canot spawn into a new session

# menu background world
var menu_refresh_seconds: float = 65
var menu_fade_time: float = 0.6
## seconds the dead board lingers before the title bars and carousel come back
var death_linger_seconds: float = 2
## menu world presets: {"generator": LevelGenerator, "mode": GameInterface.LevelMode}
var menu_boards: Array[Dictionary] = []
var _last_menu_board: int = -1
var _menu_timer: float = 0
var _menu_board_ready: bool = false
var _menu_refreshing: bool = false
var _menu_epoch: int = 0 # bumped on every state change so a stale refresh can't clobber a newer state


enum GameStatus { PLAYING, PAUSED }
enum AppStatus { BOOT, MENU, GAME }
enum MenuStatus { WORLD_DEMO, SCORES }
enum Controller { NONE, PLAYER, HAND, CAMERA, MENU_DEFAULT }
enum GameMode { QUEST }
var active_controller: Controller
var game_state: GameStatus
var app_state: AppStatus

var viewport_container: SubViewportContainer
var main_viewport: SubViewport
var logo_canvas_layer: CanvasLayer
var ui_canvas_layer: CanvasLayer
var title_screen_scene: PackedScene = load("uid://ck6muwdsbdym3")
var world_2d_scene: PackedScene = load("uid://c8bjpuv01on4i")

var container_2d: Node
var container_3d: Node
var world_2d: Node2D
var world_3d: Node3D
var camera_2d: Camera2D
var camera_3d: Camera3D

var fade_rect: ColorRect
var _fade_tween: Tween

var time: float = 0

signal game_state_changed(status: GameStatus)

signal game_started

var world_ready: bool = false

	


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.initialize()
	_retrieve_references()
	_create_fade_overlay()
	
	EntityRegistry.scan_all()
	CellTypeRegistry.scan_all()
	AccessoryArchetypeRegistry.scan_all()
	BloomEventRegistry.scan_all()
	AbilityRegistry.scan_all()
	UiController.retrieve_references(main_viewport)

	DeviceManager.initialize()
	PlayerManager.initialize()
	UiController.initialize()


	PlayerManager.join_requested.connect(_on_join_requested)
	PlayerManager.all_players_dead.connect(_on_all_players_dead)
	
	switch_app_state(AppStatus.BOOT)
	


func _process(delta: float) -> void:
	time += delta
		
	if Input.is_key_pressed(KEY_E):
		switch_app_state(AppStatus.MENU, true)
		
	_handle_control_inputs(delta)
		
	if not app_state == AppStatus.BOOT:
		PlayerManager.poll(delta)
	_tick_popup_carousel(delta)
	_tick_menu_world(delta)



func _run_boot_sequence() -> void:
	Log.info("Booting...")
	Log.info("Welcome to Dreamland!")
	UiController.ui_screen.set_message("")
	for i in range(logo_scenes.size()):
		await _show_logo(logo_scenes[i], logo_voices[i], 2.5, 0.7, 0.4)
	#await _fade(1.0, 0.6)
	UiController.ui_screen.set_bg_visible(false)
	
	
	switch_app_state(AppStatus.MENU)
	
	await _wait_for_ui()
	
	



func _initialize_world() -> void:
	world_2d = change_scene_and_wait(container_2d, world_2d_scene)
	camera_2d = Camera2D.new()
	world_2d.add_child(camera_2d)
	world_2d.process_mode = Node.PROCESS_MODE_PAUSABLE
	CameraController.reset()
	CameraController.register_camera(camera_2d)
	AudioManager.register_camera(camera_2d)
	
	EntityManager.register_ysort_entity_container(world_2d.find_child("YSort", true, false))
	EntityManager.destroy_all_entities()
	
	GameInterface.register_effects_container(container_2d)
	

## As of 2026-10-01, this function is really only used to control pausing the game.
## [member GameStatus.PAUSED] raises the UI bar to expose additional inventory information using [UiController] and pauses processes on the tree.[br]
## [member GameStatus.PLAYING] sets the UI bar to default position and unpauses the tree.[br]
## Note: the UILayer CanvasLayer is set to always process so the ui does not freeze when the tree is paused.
func switch_game_state(status: GameStatus) -> void:
	if not app_state == AppStatus.GAME:
		return
	game_state = status
	match status:
		GameStatus.PAUSED:
			_wait_for_ui()
			get_tree().paused = true
		GameStatus.PLAYING:
			_wait_for_ui()
			get_tree().paused = false
	game_state_changed.emit(game_state)


func switch_menu_state(status: MenuStatus) -> void:
	pass


## Main orchestrator for the app, switches from different modes and GUIs.
## Controls the camera through [CameraController]'s [method set_behavior_mode].[br]
## [member AppStatus.BOOT] runs the boot sequence, which scans all the resource directories.[br]
## [member AppStatus.MENU] starts a new run without the player and summons the ui scenes
func switch_app_state(status: AppStatus, forcing: bool = false) -> void:
	var previous: AppStatus = app_state
	app_state = status
	world_ready = false
	_menu_epoch += 1
	_menu_refreshing = false
	if status != AppStatus.MENU:
		_menu_board_ready = false # world is about to be replaced by something
	match status:
		AppStatus.BOOT:
			#UiController.hand.visible = false
			_run_boot_sequence()
			switch_game_mode(GameMode.QUEST)
		AppStatus.MENU:
			if previous == AppStatus.GAME:
				GameInterface.finish_run()
				_menu_board_ready = true
				_menu_timer = menu_refresh_seconds
			# when in menu mode, _tick_menu_world() and _tick_popup_carousel() are actively ticking.
			await _wait_for_ui()
			MusicController.load_layer_from_path(MusicController.Layer.MELODY, "uid://d0jg8nqdq5mfp")
			MusicController.play(true)
			UiController.ui_arcade_title.appear()
		AppStatus.GAME:
			await _fade(1, 0.6)
			UiController.ui_arcade_title.disappear()
			MusicController.stop()
			_initialize_world()
			CameraController.set_behavior_mode(CameraController.Behavior.CENTERED, 0.0, true)
			GameInterface.start_new_run(0, randi(), GameInterface.LevelMode.ONBOARDING)
			#GameInterface.start_debug_platform()
			switch_game_state(GameStatus.PLAYING)
			await _fade(0, 0.5)
			world_ready = true
			game_started.emit()
			


func switch_game_mode(to: GameMode) -> void:
	match to:
		GameMode.QUEST:
			GameInterface.active_level_gen = load("uid://bmt0fkah08ra7") # default_level_generator.tres
			GameInterface.active_spawn_cfg = load("uid://ber8fdp8shydu") # default_spawn_director_config.tres
			GameInterface.onboarding_level_gen = load("uid://bup4e47vf67r7") # onboarding_level_generator.tres
			menu_boards = [
				{"generator": load("uid://bmt0fkah08ra7"), "mode": GameInterface.LevelMode.QUEST},
				]

func toggle_pause() -> void:
	if game_state == GameStatus.PLAYING:
		switch_game_state(GameStatus.PAUSED)
		
	elif game_state == GameStatus.PAUSED:
		switch_game_state(GameStatus.PLAYING)
		

func change_scene_and_wait(container: Node, scene: PackedScene) -> Node:
	Log.info("Changing scene to %s" % scene)
	var old_scene
	if container.get_child_count() > 0:
		old_scene = container.get_child(0)
	var new_scene := scene.instantiate()
	if old_scene:
		old_scene.queue_free()
	container.add_child(new_scene)
	return new_scene
	

func clear_scene(container: Node) -> void:
	container.get_child(0).queue_free()


func load_game() -> void:
	EntityManager.clear_cache()




	
func initialize_main_menu() -> void:
	var title: Node3D = title_screen_scene.instantiate()
	main_viewport.add_child(title)
	title.camera.make_current()




# -----------------------------------
# utility stuff
# -----------------------------------
		
func _on_join_requested(slot: int, entity_id: StringName) -> void:
	if app_state != AppStatus.GAME:
		await switch_app_state(AppStatus.GAME) # also starts the run
	elif not world_ready:
		await game_started # another player already triggered the switch
	await GameInterface.spawn_player(slot, entity_id)
	
func _on_all_players_dead(_results: Array[RunResult]) -> void:
	if app_state != AppStatus.GAME:
		return
	var epoch: int = _menu_epoch
	if death_linger_seconds > 0.0:
		await get_tree().create_timer(death_linger_seconds).timeout
	# the app changed state, or a late joiner is playing on this board, while we lingered
	if epoch != _menu_epoch or app_state != AppStatus.GAME or _anyone_playing():
		return
	switch_app_state(AppStatus.MENU)

func _anyone_playing() -> bool:
	return PlayerManager.slot_states.values().any(func(s: PlayerManager.SlotState) -> bool: return s == PlayerManager.SlotState.PLAYING or s == PlayerManager.SlotState.MANAGING)
	
func _wait_for_ui() -> void:
	if not UiController.is_ready:
		await UiController.ui_ready

func _create_fade_overlay() -> void:
	fade_rect = ColorRect.new()
	fade_rect.color = Color.BLACK
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_canvas_layer.add_child(fade_rect)

func _show_logo(scene: PackedScene, voice: VoiceProfile = null, hold_time: float = 1.5, fade_in_time: float = 0.4, fade_out_time: float = 0.4) -> void:
	var logo: Control = scene.instantiate()
	logo.modulate.a = 0.0
	logo_canvas_layer.add_child(logo)
	var tween_in: Tween = create_tween()
	tween_in.tween_property(logo, "modulate:a", 1.0, fade_in_time)
	await tween_in.finished
	AudioManager.play_voice(voice, null, true, false)
	await get_tree().create_timer(hold_time).timeout
	var tween_out: Tween = create_tween()
	tween_out.tween_property(logo, "modulate:a", 0.0, fade_out_time)
	await tween_out.finished
	logo.queue_free()
		
func _fade(target_alpha: float, duration: float) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill() # newer fade supersedes the old one
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, "modulate:a", target_alpha, duration)
	await _fade_tween.finished

func _handle_control_inputs(delta: float) -> void:
	match active_controller:
		#Controller.HAND:
			#UiController.hand.control(delta)
		Controller.CAMERA:
			CameraController.directly_control(delta)



func _retrieve_references() -> void:
	var root: Node = get_tree().root
	container_2d = root.find_child("Container2D", true, false)
	container_3d = root.find_child("Container3D", true, false)
	if container_2d and container_3d:
		Log.info("Found containers successfully.")
	else:
		Log.error("An issue occurred finding containers.")
		
	viewport_container = root.find_child("SubViewportContainer", true, false)
	main_viewport = root.find_child("MainViewport", true, false)
	ui_canvas_layer = root.find_child("UI_Layer", true, false)
	if ui_canvas_layer:
		ui_canvas_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		UiController.ui_canvas_layer = ui_canvas_layer
	logo_canvas_layer = root.find_child("Logo_Layer", true, false)
	if logo_canvas_layer:
		logo_canvas_layer.process_mode = Node.PROCESS_MODE_ALWAYS

# ------------------------------------- popup carousel ---------------------------------------------

func _tick_popup_carousel(delta: float) -> void:
	if app_state != AppStatus.MENU:
		if _popup_index != -1:
			_reset_popup_carousel()
		return
	if popups.is_empty():
		return
	if _popup_index == -1:
		_advance_popup()
		return
	_popup_display_timer -= delta
	if _popup_display_timer <= 0:
		_advance_popup()
	
func _advance_popup() -> void:
	if _advancing:
		return
	_advancing = true
	var epoch: int = _carousel_epoch

	var old: MenuPopup = _current_popup
	_current_popup = null
	if is_instance_valid(old):
		old.exit()
		await old.tree_exited
	
	# the app left MENU (or carousel was reset) while old popup was exiting
	if epoch != _carousel_epoch:
		_advancing = false
		return

	_popup_index = (_popup_index + 1) % popups.size()
	_popup_display_timer = popup_times[_popup_index] if _popup_index < popup_times.size() else 5.0
	_advancing = false

	var scene: PackedScene = popups[_popup_index]
	if scene == null:
		return # this is blank slot, dont make anything
	_current_popup = scene.instantiate()
	ui_canvas_layer.add_child(_current_popup)
	_current_popup.enter()

func _reset_popup_carousel() -> void:
	if is_instance_valid(_current_popup):
		_current_popup.queue_free() # skip exit animation
	_current_popup = null
	_popup_index = -1

# ----------------------------------- menu world change --------------------------------------

func _tick_menu_world(delta: float) -> void:
	if app_state != AppStatus.MENU or _menu_refreshing:
		return
	if _menu_board_ready:
		if PlayerManager.slot_states.values().has(PlayerManager.SlotState.SELECTING):
			return # dont black out screen under an open character selector
		_menu_timer -= delta
		if _menu_timer > 0:
			return
	_refresh_menu_world()

func _refresh_menu_world() -> void:
	_menu_refreshing = true
	var epoch: int = _menu_epoch
	await _wait_for_ui()
	# if fade_rect.modulate.a < 1.0:
	# 	await _fade(1, menu_fade_time)
	if epoch != _menu_epoch:
		return # app moved on (e.g. a player joined) while fading out
	if not is_instance_valid(world_2d):
		_initialize_world()
	var preset: Dictionary = _pick_menu_board()
	GameInterface.start_new_run(randi_range(1, 50), randi(), preset.mode, preset.generator)
	CameraController.set_behavior_mode(CameraController.Behavior.CENTERED, 0, true)
	_menu_board_ready = true
	_menu_timer = menu_refresh_seconds
	_menu_refreshing = false
	# _fade(0, menu_fade_time * 2.0)

func _pick_menu_board() -> Dictionary:
	if menu_boards.is_empty():
		return {"generator": null, "mode": GameInterface.LevelMode.QUEST} # this is translated in GameInterface as a normal quest generator
	var i: int = randi_range(0, menu_boards.size() -1)
	if menu_boards.size() > 1 and i == _last_menu_board:
		i = (i + 1 + randi_range(0, menu_boards.size() - 2)) % menu_boards.size()
	_last_menu_board = i
	return menu_boards[i]
