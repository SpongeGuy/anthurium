extends Node

const PARTICLE_SHADER = preload("res://assets/resources/shaders/particle_animated.gdshader")
const GROUP: StringName = &"particles"
var number_theme: Theme = preload("uid://mujvlgvkfhuh")

## Use this function any time you need to create some sort of particle effect, like with [EntityEffectParticle].
## It's fine to use this in functions that run every tick, but i should probably make a new function for this
# func burst(profile: ParticleProfile, world_pos: Vector2, inherited_vel: Vector2 = Vector2.ZERO) -> void:
# 	var normal_amount := int(round(float(profile.amount) * (1.0 - profile.flip_h_ratio)))
# 	var flipped_amount := profile.amount - normal_amount
#
# 	if normal_amount > 0:
# 		_spawn_emitter(profile, world_pos, inherited_vel, normal_amount, false, false)
# 	if flipped_amount > 0:
# 		_spawn_emitter(profile, world_pos, inherited_vel, flipped_amount, true, false)
#
func burst(profile: ParticleProfile, world_pos: Vector2, inherited_vel: Vector2 = Vector2.ZERO) -> Array[GPUParticles2D]:
	var total: int = profile.amount
	var fh: int = int(round(total * profile.flip_h_ratio))
	var fv: int = int(round(total * profile.flip_v_ratio))
	var both: int = int(round(float(fh * fv) / total)) if total > 0 else 0
	var groups: Array = [
		[total - (fh + fv - both), false, false],
		[fh - both, true, false],
		[fv - both, false, true],
		[both, true, true],
		]
	var out: Array[GPUParticles2D] = []
	for g in groups:
		if g[0] > 0:
			out.append(_spawn_emitter(profile, world_pos, inherited_vel, g[0], g[1], g[2]))
	return out




func spawn_number(value: float, world_pos: Vector2, font_theme: Theme = number_theme) -> void:
	var label := Label.new()
	label.text = str(int(value))
	label.theme = font_theme
	EntityManager._entity_container.add_child(label)
	label.global_position = world_pos
	label.z_index = 5
	label.add_to_group(GROUP)
	var end_position: Vector2 = SpatialUtil.random_position(label.global_position, 10, 40)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position", end_position, 1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.chain().tween_callback(label.queue_free).set_delay(randf_range(0, 2))


func clear_all_particles() -> void:
	for n in get_tree().get_nodes_in_group(GROUP):
		n.queue_free()


# ---------------------------- helpers ------------------------------------



func _spawn_emitter(
	profile: ParticleProfile,
	world_pos: Vector2,
	inherited_vel: Vector2,
	amount: int,
	flip_h: bool,
	flip_v: bool
) -> GPUParticles2D:
	var emitter := GPUParticles2D.new()
	emitter.emitting = false
	emitter.add_to_group(GROUP)

	EntityManager._entity_container.add_child(emitter)
	emitter.global_position = world_pos

	var mat: ParticleProcessMaterial = profile.process_material.duplicate()
	_inject_velocity(mat, inherited_vel)
	emitter.process_material = mat

	var draw_mat := ShaderMaterial.new()
	draw_mat.shader = PARTICLE_SHADER
	draw_mat.set_shader_parameter("flip_h", flip_h)
	draw_mat.set_shader_parameter("flip_v", flip_v)
	emitter.material = draw_mat

	emitter.texture = profile.texture
	emitter.amount = amount
	emitter.one_shot = profile.one_shot
	emitter.explosiveness = profile.explosiveness
	emitter.amount_ratio = profile.amount_ratio
	emitter.randomness = profile.randomness
	emitter.local_coords = false
	emitter.lifetime = _resolve_lifetime(profile)

	_apply_animation(emitter, mat, draw_mat, profile)

	emitter.emitting = true
	if profile.one_shot:
		emitter.finished.connect(emitter.queue_free)
	elif profile.emitter_duration > 0.0:
		_expire_emitter(emitter, profile.emitter_duration)

	return emitter


func _inject_velocity(mat: ParticleProcessMaterial, vel: Vector2) -> void:
	if vel == Vector2.ZERO:
		return
	var speed := vel.length()
	# GPUParticles2D uses 3D direction vectors internally
	mat.direction = Vector3(vel.x / speed, vel.y / speed, 0.0)
	mat.spread = 0.0   # caller's profile spread still applies after this
	mat.initial_velocity_min = speed * 0.85
	mat.initial_velocity_max = speed * 1.15


func _apply_animation(emitter: GPUParticles2D, mat: ParticleProcessMaterial, draw_mat: ShaderMaterial, profile: ParticleProfile) -> void:
	var anim: SpriteAnimation = profile.animation
	if not anim:
		return

	var start_frame := anim.row * profile.h_frames + anim.column

	draw_mat.set_shader_parameter("h_frames", profile.h_frames)
	draw_mat.set_shader_parameter("v_frames", profile.v_frames)
	draw_mat.set_shader_parameter("anim_frames", anim.frames)
	draw_mat.set_shader_parameter("start_frame", start_frame)
	draw_mat.set_shader_parameter("anim_loop", anim.loop)
	draw_mat.set_shader_parameter("particle_lifetime", emitter.lifetime)
	var fps_max: float = anim.speed_max if anim.speed_max > anim.speed else anim.speed
	draw_mat.set_shader_parameter("anim_fps_min", anim.speed)
	draw_mat.set_shader_parameter("anim_fps_max", fps_max)
	draw_mat.set_shader_parameter("start_offset_min", clampi(anim.start_frame_min, 0, anim.frames - 1))
	draw_mat.set_shader_parameter("start_offset_max", clampi(anim.start_frame_max, 0, anim.frames - 1))


func _resolve_lifetime(profile: ParticleProfile) -> float:
	if profile.lifetime > 0.0:
		return profile.lifetime
	if profile.animation and profile.animation.speed > 0.0:
		return float(profile.animation.frames) / profile.animation.speed
	return 1

func _expire_emitter(emitter: GPUParticles2D, duration: float) -> void:
	await get_tree().create_timer(duration).timeout
	if not is_instance_valid(emitter):
		return
	emitter.emitting = false
	await get_tree().create_timer(emitter.lifetime).timeout
	if is_instance_valid(emitter):
		emitter.queue_free()
