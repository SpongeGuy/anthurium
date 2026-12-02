class_name AbilityChargeAndSmash extends Ability

@export var damage: float = 3.0

var n: String = "Charge and Smash"
var d: Texture2D = load("uid://2a6wqgqiqk6n")

@export var usage_effect: EntityEffect = preload("uid://dmf1c7kgwsiil") # portal warping effect TODO TEMPORARY

func initialize() -> void:
	display_name = n
	display_icon = d
	
	if not facing:
		facing = entity.get_component(FacingComponent)
	if not physics:
		physics = entity.get_component(PhysicsComponent)
		
	hurtbox = Hurtbox.new(damage)
	hurtbox.create_circular_collision_shape(20, 0)
	hurtbox.knockback_multiplier = 5
	created_nodes.append(hurtbox)
	entity.add_child(hurtbox)
	
	charge_force = entity.mass * 1000
	


# create a unique direction that lerps to where the entity is facing through a multiplier
# apply constant force to the entity towards the unique direction
# do damage to tiles near the entity
var force_direction: Vector2
var dir_change_factor: float = 1.5

var facing: FacingComponent
var physics: PhysicsComponent

var _timer: float = 0.0
var charge_timer_duration: float = 3.0

var charge_force: float

var hurtbox: Hurtbox

var ability_active: bool = false

var collisions: int = 0
var max_collisions: int = 5

func _execute() -> void:
	_timer = charge_timer_duration
	physics.wall_collision.connect(_on_collision)
	physics.entity_collision.connect(_on_entity_collision)
	force_direction = facing.get_direction()
	hurtbox.set_behavior_type(Hurtbox.BehaviorType.CONSTANT)
	ability_active = true
	collisions = 0
	
	

func _physics_process(delta: float) -> void:
	if (_timer < 0.0 or collisions > max_collisions) and ability_active:
		finish_ability()
		return
	if not ability_active:
		return
	_timer -= delta
	if not facing:
		return
	force_direction = lerp(force_direction, facing.get_direction(), dir_change_factor * delta)
	force_direction = force_direction.normalized()

	physics.apply_force(force_direction, charge_force)
	
func finish_ability() -> void:
	finished.emit()
	if not is_instance_valid(entity):
		return
	if is_instance_valid(physics) and physics.wall_collision.is_connected(_on_collision):
		physics.wall_collision.disconnect(_on_collision)
	ability_active = false
	if is_instance_valid(hurtbox):
		hurtbox.set_behavior_type(Hurtbox.BehaviorType.DEFAULT)
	return

func on_pressed(_modifier: bool) -> void:
	if ability_active:
		return
	execute()
	
func on_held(_hold_duration: float, _delta: float, _modifier: bool) -> void:
	pass
	
func on_released(_hold_duration: float, _modifier: bool) -> void:
	pass



func _on_collision(_node: Node) -> void:
	if not is_instance_valid(entity):
		return
	WorldGrid.damage_circle(WorldGrid.world_to_tile(entity.global_position), 1, 25)
	collisions += 1

func _on_entity_collision(_node: Node) -> void:
	collisions += max_collisions
