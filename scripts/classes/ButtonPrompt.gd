class_name ButtonPrompt

const SHEETS: Dictionary = {
	&"a": preload("uid://drinvsr4hs08p"),
	&"b": preload("uid://n5toj4x3h1h"),
	&"x": preload("uid://uqjhbq6kaele"),
	&"y": preload("uid://df0pfw1bbxjye"),
	&"rb": preload("uid://c5oibmy1patir"),
	}

static func create(button: StringName) -> AnimatedSprite:
	var s: AnimatedSprite = AnimatedSprite.new()
	s.texture = (SHEETS[button])
	var anim: SpriteAnimation = SpriteAnimation.new()
	anim.frames = 2
	anim.row = 0
	anim.column = 0
	anim.speed = 0.25
	anim.loop = true
	s.hframes = 2
	s.set_animation(anim)
	s.visible = false
	return s
