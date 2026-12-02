shader_type canvas_item;

uniform int h_frames  : hint_range(1, 64) = 1;
uniform int v_frames  : hint_range(1, 64) = 1;
uniform int anim_frames = 1;   // frames in this animation (not total sheet frames)
uniform int start_frame = 0;   // first frame index in the full sheet
uniform bool anim_loop = false;
uniform bool flip_h = false;
uniform bool flip_v = false;

uniform float anim_fps = 1.0; // SpriteAnimation.speed
uniform float anim_fps_min = 1.0;
uniform float anim_fps_max = 1.0;

uniform float particle_lifetime = 1.0; // seconds, mirrors the emitter's lifetime

uniform float start_offset_min = 0; // in frames, relative to the animation's first frame
uniform float start_offset_max = 0;

float hash11(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
    float fw = 1.0 / float(h_frames);
    float fh = 1.0 / float(v_frames);

    // Scale quad down to a single frame's dimensions
    VERTEX *= vec2(fw, fh);

	
	// INSTANCE_CUSTOM.y is normalized particle age: 0.0 (birth) to 1.0 (death)
	float r1 = hash11(float(INSTANCE_ID) + 0.1);
	float r2 = hash11(float(INSTANCE_ID) + 7.7);
	float fps = mix(anim_fps_min, anim_fps_max, r1);
	float offset = floor(mix(float(start_offset_min), float(start_offset_max) + 0.999, r2));
	float pos = INSTANCE_CUSTOM.y * particle_lifetime * fps + offset;

    int anim_frame;
    if (anim_loop) {
        anim_frame = int(mod(pos, float(anim_frames)));
    } else {
        anim_frame = clamp(int(pos), 0, anim_frames - 1);
    }

    int actual_frame = start_frame + anim_frame;
    int fx = actual_frame % h_frames;
    int fy = actual_frame / h_frames;

    vec2 uv = UV;
    if (flip_h) uv.x = 1.0 - uv.x;
    if (flip_v) uv.y = 1.0 - uv.y;

    UV = vec2(float(fx) * fw + uv.x * fw,
              float(fy) * fh + uv.y * fh);
}