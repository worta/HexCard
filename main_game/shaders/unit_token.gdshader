shader_type canvas_item;

// Coherent gothic chiaroscuro color-grading + Sin-tinted rim light + status states + death dissolve
uniform vec4 shadow_tint : source_color = vec4(0.14, 0.08, 0.14, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0, 0.92, 0.76, 1.0);
uniform vec4 rim_color : source_color = vec4(0.95, 0.35, 0.25, 1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.10;
uniform float contrast : hint_range(0.5, 2.0) = 1.04;
uniform float brightness : hint_range(0.5, 2.0) = 1.22;
uniform float rim_strength : hint_range(0.0, 2.5) = 0.72;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.015;

// Status & combat visual states
uniform float burn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float shield_amount : hint_range(0.0, 1.0) = 0.0;
uniform float vuln_amount : hint_range(0.0, 1.0) = 0.0;
uniform float enrage_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.55, 0.18, 1.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	// Subtle heat-shimmer distortion when burning or enraged
	float shimmer = max(burn_amount * 0.65, enrage_amount * 0.5);
	if (shimmer > 0.01) {
		uv.x += sin(uv.y * 28.0 - TIME * 9.0) * 0.0028 * shimmer;
	}

	vec4 tex = texture(TEXTURE, uv) * COLOR;
	if (tex.a < 0.01) {
		discard;
	}

	// Death disintegration dissolve with glowing ember border
	bool is_dissolve_edge = false;
	if (dissolve_amount > 0.001) {
		float n = value_noise(uv * 16.0) * 0.65 + value_noise(uv * 34.0) * 0.35;
		// Bias slightly so feet-to-head or organic ash disintegration looks dynamic
		float threshold = dissolve_amount * 1.15;
		if (n < threshold - 0.10) {
			discard;
		}
		if (n < threshold) {
			float edge_t = 1.0 - smoothstep(threshold - 0.10, threshold, n);
			vec3 ember = mix(dissolve_edge_color.rgb * 1.45, vec3(1.0, 0.95, 0.72), edge_t);
			COLOR = vec4(ember, tex.a);
			is_dissolve_edge = true;
		}
	}

	if (!is_dissolve_edge) {

	// Luminance for gentle warm chiaroscuro grading (keeps sprites bright & readable)
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 graded = mix(tex.rgb, vec3(lum), desaturate);
	graded = (graded - 0.5) * contrast + 0.5;
	graded = clamp(graded * brightness, 0.0, 1.0);

	// Subtle warm oil-painting tint without crushing dark colors
	vec3 duo = mix(shadow_tint.rgb, highlight_tint.rgb, lum);
	graded = mix(graded, duo, 0.10);

	// Crisp alpha-edge rim outline tinted by Sin color so sprites pop off dark hexes
	vec2 px = TEXTURE_PIXEL_SIZE * 1.4;
	float edge = 0.0;
	edge += (1.0 - texture(TEXTURE, uv + vec2(px.x, 0.0)).a);
	edge += (1.0 - texture(TEXTURE, uv - vec2(px.x, 0.0)).a);
	edge += (1.0 - texture(TEXTURE, uv + vec2(0.0, px.y)).a);
	edge += (1.0 - texture(TEXTURE, uv - vec2(0.0, px.y)).a);
	edge = clamp(edge * 0.5, 0.0, 1.0);

	float dynamic_rim = rim_strength + enrage_amount * (0.45 + 0.25 * sin(TIME * 7.0));
	vec3 effective_rim = mix(rim_color.rgb, vec3(1.0, 0.42, 0.16), enrage_amount * 0.55);
	graded += effective_rim * edge * dynamic_rim;

	// Burn status: flickering upward flame rim + warm ember underglow
	if (burn_amount > 0.01) {
		float flame_n = value_noise(vec2(uv.x * 10.0, uv.y * 10.0 + TIME * 5.5));
		vec3 fire_col = mix(vec3(1.0, 0.30, 0.06), vec3(1.0, 0.85, 0.28), flame_n);
		graded += fire_col * (edge * 0.95 + flame_n * 0.18) * burn_amount;
	}

	// Shielded status: diagonal arcane cyan-gold sheen sweep
	if (shield_amount > 0.01) {
		float sweep = sin((uv.x * 3.2 - uv.y * 2.2) - TIME * 3.4);
		float band = smoothstep(0.78, 0.98, sweep);
		vec3 shield_col = vec3(0.45, 0.88, 1.0);
		graded += shield_col * (band * 0.36 + edge * 0.35) * shield_amount;
	}

	// Vulnerable status: pulsing purple-crimson warning pulse
	if (vuln_amount > 0.01) {
		float pulse = 0.5 + 0.5 * sin(TIME * 6.0);
		vec3 vuln_col = vec3(0.95, 0.24, 0.62);
		graded = mix(graded, graded * vec3(1.08, 0.86, 0.96) + vuln_col * 0.14, vuln_amount * (0.45 + 0.35 * pulse));
		graded += vuln_col * edge * 0.55 * vuln_amount * (0.6 + 0.4 * pulse);
	}

	// Very subtle organic grain
	float g = (hash12(floor(uv * 160.0)) - 0.5) * grain_strength;
	graded += vec3(g);

	// Crisp damage flash
	graded = mix(graded, vec3(1.0, 0.96, 0.88), flash_amount);

	COLOR = vec4(clamp(graded, 0.0, 1.0), tex.a);
	}
}
