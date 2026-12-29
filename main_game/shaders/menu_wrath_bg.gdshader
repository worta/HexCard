shader_type canvas_item;

uniform float time_scale : hint_range(0.1, 2.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	float t = TIME * time_scale;

	vec4 tex = texture(TEXTURE, uv);
	vec3 col = tex.rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	// Dynamic glowing lava & ember fissures (warm orange/red/gold pixels in the chasm)
	float warmth = clamp((col.r - col.b) * 1.8, 0.0, 1.0);
	float lava_mask = warmth * smoothstep(0.28, 0.72, col.r) * smoothstep(0.25, 0.65, uv.y);
	float lava_pulse = 0.5 + 0.5 * sin(t * 1.7 + uv.y * 8.0 + sin(uv.x * 10.0 - t * 0.9));
	float lava_flicker = 0.5 + 0.5 * sin(t * 3.4 - uv.y * 14.0);
	col += vec3(1.0, 0.42, 0.10) * lava_mask * (0.22 * lava_pulse + 0.10 * lava_flicker);

	// Dynamic storm lightning flicker in the upper sky
	float bolt_mask = smoothstep(0.55, 0.88, lum) * smoothstep(0.35, 0.68, col.b) * smoothstep(0.62, 0.15, uv.y);
	float storm_wave = pow(max(0.0, sin(t * 0.85) * sin(t * 2.3 + 0.7) * sin(t * 5.1 + 1.9)), 4.0);
	col += vec3(0.92, 0.86, 1.0) * bolt_mask * (0.15 + 0.65 * storm_wave);
	// Soft surrounding cloud illumination during lightning flashes
	float sky_mask = smoothstep(0.58, 0.05, uv.y);
	col += vec3(0.38, 0.22, 0.26) * sky_mask * storm_wave * 0.22;

	// Subtle dark center scrim & outer vignette so title and buttons stay crisp
	float center_dist = length((uv - vec2(0.5, 0.5)) * vec2(1.0, 1.2));
	float center_scrim = smoothstep(0.46, 0.06, center_dist) * 0.40;
	float edge_vignette = smoothstep(0.50, 0.98, center_dist) * 0.38;
	col *= (1.0 - center_scrim - edge_vignette);

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
