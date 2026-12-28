shader_type canvas_item;

uniform int anim_mode = 0; // 0 = fish tail-wag swim, 1 = crab/floor-boss claw & leg sway
uniform float swim_phase = 0.0;
uniform float wave_amp = 0.032;
uniform float hit_flash = 0.0;
uniform float rainbow_mode = 0.0;
uniform float enraged_glow = 0.0;
uniform float hue_shift = 0.0;
uniform float sat_mult = 1.0;
uniform float val_mult = 1.0;
uniform vec3 accent_tint = vec3(1.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.36, 0.30, 1.0);

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec2 uv = UV;

	if (anim_mode == 0) {
		// Smooth fish swimming wave: head (UV.x -> 1) stays steady while fan tail (UV.x -> 0) undulates
		float tail_w = pow(clamp(1.0 - uv.x, 0.0, 1.0), 1.65);
		uv.y += sin(swim_phase - uv.x * 5.2) * wave_amp * tail_w;
	} else if (anim_mode == 1) {
		// Crab / seafloor boss animation: legs scuttle at bottom, pincers subtly bob at top
		float leg_w = smoothstep(0.58, 0.95, uv.y);
		float side_sign = uv.x < 0.5 ? -1.0 : 1.0;
		uv.y += sin(swim_phase + uv.x * 9.0) * (wave_amp * 0.55) * leg_w;
		float claw_w = smoothstep(0.45, 0.10, uv.y) * smoothstep(0.18, 0.38, abs(uv.x - 0.5));
		uv.y += sin(swim_phase * 0.65 + side_sign) * (wave_amp * 0.65) * claw_w;
	}

	vec4 tex = vec4(0.0);
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		tex = texture(TEXTURE, uv);
	}

	vec3 col = tex.rgb;

	// Vibrant natural fish color morphing OR animated prismatic Rainbow morph (preserves dark outlines & crisp white eyes)
	if (rainbow_mode > 0.01) {
		vec3 hsv = rgb2hsv(col);
		float chroma_mask = smoothstep(0.06, 0.22, hsv.y) * smoothstep(0.10, 0.24, hsv.z);
		float body_mask = smoothstep(0.14, 0.34, hsv.z);
		float wave_hue = fract(uv.x * 0.82 - uv.y * 0.44 - TIME * 0.26);
		vec3 rb_hsv = vec3(wave_hue, clamp(max(hsv.y * 1.18, 0.62), 0.0, 1.0), clamp(hsv.z * 1.10, 0.0, 1.0));
		vec3 rb_rgb = hsv2rgb(rb_hsv);
		float blend_w = clamp(max(chroma_mask * 0.92, body_mask * 0.48), 0.0, 0.92) * rainbow_mode;
		col = mix(col, rb_rgb, blend_w);
	} else if (abs(hue_shift) > 0.001 || abs(sat_mult - 1.0) > 0.001 || abs(val_mult - 1.0) > 0.001) {
		vec3 hsv = rgb2hsv(col);
		float chroma_mask = smoothstep(0.08, 0.24, hsv.y) * smoothstep(0.10, 0.24, hsv.z);
		float body_mask = smoothstep(0.14, 0.34, hsv.z);
		vec3 shifted_hsv = hsv;
		shifted_hsv.x = fract(hsv.x + hue_shift);
		shifted_hsv.y = clamp(hsv.y * sat_mult, 0.0, 1.0);
		float v_mask = val_mult >= 1.0 ? body_mask : chroma_mask;
		shifted_hsv.z = clamp(hsv.z * mix(1.0, val_mult, v_mask), 0.0, 1.0);
		vec3 morphed = hsv2rgb(shifted_hsv);
		morphed = clamp(morphed * mix(vec3(1.0), accent_tint, chroma_mask * 0.85), vec3(0.0), vec3(1.0));
		col = mix(col, morphed, max(chroma_mask, body_mask * abs(val_mult - 1.0)));
	}

	col *= tint_color.rgb;

	// Pulsing crimson heat tint when Boss is Enraged
	if (enraged_glow > 0.01) {
		col = mix(col, vec3(1.0, 0.24, 0.16), enraged_glow * 0.24);
	}

	// Crisp damage flash
	if (hit_flash > 0.01) {
		col = mix(col, flash_color.rgb, clamp(hit_flash * 0.72, 0.0, 0.85));
	}

	COLOR = vec4(col, tex.a * tint_color.a * COLOR.a);
}
