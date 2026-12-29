shader_type canvas_item;

uniform vec4 sin_tint : source_color = vec4(0.88, 0.25, 0.30, 1.0);

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.22;

	vec4 tex = texture(TEXTURE, uv);
	vec3 col = tex.rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	// Subtle Sin-colored atmospheric tint on the distant arch haze & warm rim highlights
	float warm_haze = clamp((col.r - col.b) * 2.2, 0.0, 1.0) * smoothstep(0.06, 0.26, lum);
	float breathe = 0.85 + 0.15 * sin(t + uv.x * 3.0);
	col = mix(col, col * mix(vec3(1.0), sin_tint.rgb * 1.35, 0.38), 0.55);
	col += sin_tint.rgb * warm_haze * 0.18 * breathe;

	// Keep the central fighting area calm and dark so hexes and units always stand out
	float center_d = length((uv - vec2(0.5, 0.42)) * vec2(1.15, 1.35));
	float center_calm = smoothstep(0.46, 0.06, center_d);
	col *= (1.0 - center_calm * 0.16);

	// Soft outer vignette (keeps upper-left/right gothic arches clearly visible)
	col *= 1.0 - smoothstep(0.68, 1.18, center_d) * 0.24;

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
