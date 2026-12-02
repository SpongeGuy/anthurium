extends Component
class_name InteractableComponent

signal interacted(source: Entity)

signal focused(source: Entity)
signal unfocused(source: Entity)

@export var flash_material: ShaderMaterial = load('uid://7uhb7uu6inj6')
@export var effect: EntityEffect
@export var flash_target: CanvasItem
var recently_interacted: Entity
var focus_sources: Array[Entity] = []

func interact(source: Entity) -> void:
	recently_interacted = source
	interacted.emit(source)
	if effect:
		effect.execute(entity)
	
	
	
func add_focus(source: Entity) -> void:
	if focus_sources.has(source):
		return
	focus_sources.append(source)
	focused.emit(source)
	if PlayerManager.is_entity_player(source):
		play_flash(_get_flash_target())

func remove_focus(source: Entity) -> void:
	if not focus_sources.has(source):
		return
	focus_sources.erase(source)
	unfocused.emit(source)

func is_focused_by_player() -> bool:
	return focus_sources.any(func(e: Entity) -> bool: return is_instance_valid(e) and PlayerManager.is_entity_player(e))

func _get_flash_target() -> CanvasItem:
	if flash_target:
		return flash_target
	var sprites: Array[Node] = entity.find_children("*", "Sprite2D", false, false)
	return sprites[0] if not sprites.is_empty() else null


var _active_flash_material: ShaderMaterial
var _original_material: Material
var _flash_tween: Tween
var _active_flash_target: CanvasItem
@export var flash_duration: float = 0.2
func play_flash(flash_target: CanvasItem) -> void:
	if not flash_target or not flash_material:
		return
		
	_cancel_flash()

	_original_material = flash_target.material
	_active_flash_material = flash_material.duplicate()
	_active_flash_material.set_shader_parameter("progress", 1.0) # start normal
	_active_flash_target = flash_target

	flash_target.material = _active_flash_material

	var stage: float = flash_duration / 4.0
	_flash_tween = create_tween()
	_flash_tween.tween_callback(func(): _active_flash_material.set_shader_parameter("progress", 0.0)) # white
	_flash_tween.tween_callback(func(): _active_flash_material.set_shader_parameter("progress", 1.0)).set_delay(stage) # normal
	_flash_tween.tween_callback(func(): _active_flash_material.set_shader_parameter("progress", 0.0)).set_delay(stage) # white
	_flash_tween.tween_callback(func(): _active_flash_material.set_shader_parameter("progress", 1.0)).set_delay(stage) # normal
	_flash_tween.finished.connect(_cancel_flash)

			
func _cancel_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null

	if _active_flash_target and is_instance_valid(_active_flash_target):
		if _active_flash_target.material == _active_flash_material:
			_active_flash_target.material = _original_material

	_active_flash_material = null
	_active_flash_target = null
	_original_material = null
