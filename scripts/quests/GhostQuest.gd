class_name GhostQuest extends Quest




# ----------------------------------------------
# KILL QUEST
# ----------------------------------------------

# at the start of a level, ghosts will spawn in and begin to wander around or orbit around the map center.
# ghost points will be calculated and then ghosts will spawn in.
# the algorithm will always try to spawn in a ghost with the highest amount of points.
# after the calamity timer elapses, all ghosts will become aggressive.

# ------------ PACING -----------------------
var expected_points_per_second: float = 1.5 ## ghost points a player is expected to clear per second of fighting
var base_clear_seconds: float = 14.0 ## target seconds to clear a board (base + per_level * level)
var clear_seconds_per_level: float = 1.0
var tile_size_influence: float = 0.25 ## 0 = board size ignored; 1 = budget scales fully with ground tiles
var reference_tiles: float = 400.0
var calamity_slack: float = 2.5 ## calamity arrives this many times later than the target clear time


var _calamity_fired: bool = false
var _elapsed: float = 0.0


var budget_params: Array[Dictionary] = []


## set when the quest is reset. allocated budget
var total_ghost_points: int = 0
## part of the budget not yet turned into ghosts
var unspent_ghost_points: int = 0
## sum of the values of all alive ghosts
var current_ghost_energy: int = 0

var ghost_quest_ratio: float = 0.1

var kills: int = 0
var kill_quest_complete: bool = false

var ghosts: Array[Entity] = []
var ghost_values: Dictionary[int, StringName] = {
	1: "ghost",
	2: "ghost",
	5: "ghost",
	10: "ghost",
	25: "ghost",
	50: "ghost",
	100: "ghost",
}

var spawning_ghosts: bool = false
var target_ghost: Entity

# timer is set to (ground_tile_count * entities_per_ground_tile + level_value * entities_per_level * 15)
var _ghost_calamity_timer: float = 0
var ghost_calamity_timer_length: float = 100

var _ghost_spawn_timer: float = 0.0
var ghost_spawn_timer_length: float = 0.5

# entities should send out a signal when they are killed (on HealthComponent cuz im lazy).
# when an entity dies, that signal is intercepted by the target ghost and their ghost points are decremented based on how many points that entity was worth.
# when the ghost runs out of ghost points, it despawns and sends out a signal. this signal is intercepted here and a new target ghost is chosen.

# ghost points should scale with (level value) and (ground_tile_count)







func start(ctx: Dictionary) -> void:
	var ground_tile_count: int = ctx.ground_tile_count
	var level_value: int = ctx.level_value
	# ghost_calamity_timer_length = ctx.get(ghost_calamity_timer_length)

	var clear_seconds: float = base_clear_seconds + clear_seconds_per_level * level_value
	var size_scale: float = clampf(lerpf(1.0, ground_tile_count / reference_tiles, tile_size_influence), 0.6, 1.6)
	var needed: float = expected_points_per_second * clear_seconds * size_scale

	# only (1 - ratio) of the budget has to be killed so inflate budget to match
	total_ghost_points = maxi(10, roundi(needed / (1 - ghost_quest_ratio)))
	ghost_calamity_timer_length = clear_seconds * calamity_slack

	unspent_ghost_points = total_ghost_points



	# budget_params = [
	# 	{"label": "level value", "value": level_value},
	# 	{"label": "ground tiles", "value": ground_tile_count},
	# 	{"label": "base clear seconds", "value": base_clear_seconds},
	# 	{"label": "clear seconds / level", "value": clear_seconds_per_level},
	# 	{"label": "=> target clear seconds", "value": clear_seconds},
	# 	{"label": "reference tiles", "value": reference_tiles},
	# 	{"label": "tile size influence", "value": tile_size_influence},
	# 	{"label": "=> size scale", "value": size_scale},
	# 	{"label": "expected points / sec", "value": expected_points_per_second},
	# 	{"label": "=> points to clear", "value": needed},
	# 	{"label": "quest ratio (left over)", "value": ghost_quest_ratio},
	# 	{"label": "=> total budget", "value": total_ghost_points},
	# 	{"label": "calamity slack", "value": calamity_slack},
	# 	{"label": "=> calamity at (s)", "value": ghost_calamity_timer_length},
	# 	]


	if ghosts.size() > 0:
		for g in ghosts:
			g.queue_free()
	ghosts.clear()
	kills = 0
	kill_quest_complete = false
	current_ghost_energy = 0

	if not EventBus.entity_died.is_connected(_on_entity_death):
		EventBus.entity_died.connect(_on_entity_death)


	spawning_ghosts = true




func tick(delta: float) -> void:
	if is_complete:
		return

	_elapsed += delta
	
	# spawn ghosts until we've run out of points in current_ghost_points.
	# in reset_ghost_quest, current_ghost_points is set to total_ghost_points.
	# total_ghost_points is not changed except between levels.
	if spawning_ghosts:
		_ghost_spawn_timer -= delta
		if _ghost_spawn_timer <= 0:
			_ghost_spawn_timer = ghost_spawn_timer_length
			_try_summon_ghost()
		return
	_recalculate_ghost_energy()
	if float(current_ghost_energy) / float(total_ghost_points) <= ghost_quest_ratio:
		finish(QuestResult.SUCCESS)
	_ghost_calamity_timer += delta
	
	# GHOST CALAMITY
	if not _calamity_fired and _ghost_calamity_timer >= ghost_calamity_timer_length:
		_calamity_fired = true
		# change all the behavior of the ghosts to be aggressive
		EventBus.ghost_calamity_triggered.emit()

func shutdown() ->  void:
	if EventBus.entity_died.is_connected(_on_entity_death):
		EventBus.entity_died.disconnect(_on_entity_death)


func _try_summon_ghost() -> int:
	if unspent_ghost_points <= 0:
		spawning_ghosts = false
		return 0
	var rng: RandomNumberGenerator = RunRng.get_stream("ghosts")
	var best: int = 0

	var affordable: Array[int] = []
	for k: int in ghost_values.keys():
		if k <= unspent_ghost_points:
			affordable.append(k)
	best = affordable[rng.randi_range(0, affordable.size() - 1)]
	
	var spawn_pos: Vector2 = SpatialUtil.get_random_offscreen_position(CameraController.camera, rng)

	var ghost: Entity = EntityManager.simple_spawn(ghost_values[best], spawn_pos)
	ghost.modulate = Color(1, 1, 1, 0.3)
	var g_component: GhostComponent = ghost.get_component(GhostComponent)
	g_component.ghost_points_exhausted.connect(_on_ghost_exhausted)
	g_component.set_ghost_points(best)
	ghost.tree_exiting.connect(_on_ghost_leaving.bind(ghost))

	ghosts.append(ghost)
	unspent_ghost_points -= best
	_recalculate_ghost_energy()


	if not target_ghost:
		_set_ghost_target_to(ghost)
	return best

	

func _on_ghost_leaving(ghost: Entity) -> void:
	ghosts.erase(ghost)
	if ghost == target_ghost:
		target_ghost = null
	_recalculate_ghost_energy()

func _recalculate_ghost_energy() -> void:
	ghosts = ghosts.filter(func(g: Entity) -> bool: return is_instance_valid(g))
	current_ghost_energy = 0
	for g in ghosts:
		var ghost_component: GhostComponent = g.get_component(GhostComponent)
		current_ghost_energy += ghost_component.ghost_points


func _on_ghost_exhausted(entity: Entity) -> void:
	ghosts.erase(entity)
	_recalculate_ghost_energy()
	if entity == target_ghost:
		_choose_new_ghost_target()


func _choose_new_ghost_target() -> void:
	ghosts = ghosts.filter(func(g: Entity) -> bool: return is_instance_valid(g))
	if ghosts.size() <= 0:
		target_ghost = null
		return
	var rng: RandomNumberGenerator = RunRng.get_stream("ghosts")
	var index: int = rng.randi_range(0, ghosts.size() - 1)
	_set_ghost_target_to(ghosts[index])


func _set_ghost_target_to(entity: Entity) -> void:
	target_ghost = entity
	target_ghost.modulate = Color(1, 0, 0, 0.5)
	Log.debug("New ghost target targeted! %s" % target_ghost)


func _on_entity_death(entity: Entity) -> void:
	if entity.has_component(GhostComponent):
		return
	if not is_instance_valid(target_ghost):
		_choose_new_ghost_target()
	if not is_instance_valid(target_ghost):
		return
	var ghost_component: GhostComponent = target_ghost.get_component(GhostComponent)
	ghost_component.decrement_ghost_points(entity.ghost_value)


func calamity_elapsed() -> float:
	return _ghost_calamity_timer

func calamity_fired() -> bool:
	return _ghost_calamity_timer >= ghost_calamity_timer_length

