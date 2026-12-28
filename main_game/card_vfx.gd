extends Node2D

class_name CardVfx

# 25 signature cards with bespoke visual SFX presets
const SIGNATURE_VFX: Dictionary = {
	# Wrath (5)
	&"hellfire_cleave": "twin_slash",
	&"incendios_lash": "flame_nova",
	&"cinder_nova": "flame_nova",
	&"ring_of_fire": "fire_ring",
	&"fury_unbound": "crit_burst",
	# Sloth (4)
	&"crushing_inertia": "seismic_slam",
	&"avalanche_of_sloth": "seismic_slam",
	&"iron_maiden": "thorn_crown",
	&"sunken_bastion": "shield_dome",
	# Lust (4)
	&"velvet_step": "silk_spiral",
	&"sirens_kiss": "twin_slash",
	&"phantom_partner": "silk_spiral",
	&"crescendo": "crit_burst",
	# Gluttony (3)
	&"feast_of_ash": "seismic_slam",
	&"bloated_body_slam": "seismic_slam",
	&"blood_feast": "flame_nova",
	# Envy (3)
	&"bitter_transference": "mirror_shatter",
	&"spiteful_reflection": "mirror_shatter",
	&"usurp_the_crown": "crown_flash",
	# Greed (3)
	&"midas_reckoning": "gold_shower",
	&"royal_treasury": "gold_shower",
	&"sovereigns_tax": "gold_shower",
	# Pride (3)
	&"crowns_decree": "crown_flash",
	&"judgement_of_thorns": "thorn_crown",
	&"crown_of_nails": "thorn_crown",
}

func play_card_fx(card: Card, target_pos: Vector2, is_enemy_sig: bool = false, caster_pos: Vector2 = Vector2.INF) -> void:
	if card == null or DisplayServer.get_name() == "headless":
		return
	var col := card.get_primary_color()
	var cid: StringName = card.get_effective_id()
	var preset: String = str(SIGNATURE_VFX.get(cid, ""))
	var is_big := is_enemy_sig or card.rarity == "Forbidden" or card.rarity == "Rare" or ("Power" in card.tags)

	# Caster -> Target travel FX for ranged cards (fireball comet or jagged lightning/curse beam)
	if caster_pos != Vector2.INF and caster_pos.distance_to(target_pos) > 76.0:
		var kind := card.get_highlight_kind()
		if kind == &"attack" or preset in ["flame_nova", "mirror_shatter", "crown_flash", "gold_shower"]:
			var use_beam := (preset in ["mirror_shatter", "crown_flash", "thorn_crown"]) or (Card.Sin.ENVY in card.sins) or (Card.Sin.PRIDE in card.sins) or (Card.Sin.SLOTH in card.sins)
			if use_beam:
				_spawn_lightning_beam(caster_pos + Vector2(0, -18), target_pos + Vector2(0, -14), col, is_big)
			else:
				_spawn_comet_projectile(caster_pos + Vector2(0, -18), target_pos + Vector2(0, -14), col, is_big)

	if preset != "":
		_play_signature_preset(preset, target_pos, col)
		return

	# Expanding shockwave ring + subtle light flash
	_spawn_ring(target_pos, col, 96.0 if is_big else 60.0, 0.36 if is_big else 0.24, 4.0 if is_big else 2.5)
	_spawn_light_flash(target_pos, col, 1.15 if is_big else 0.72, 2.2 if is_big else 1.5, 0.24)

	if card.get_highlight_kind() == &"attack":
		_spawn_slash(target_pos, col, is_big)
		if Card.Sin.WRATH in card.sins:
			_spawn_flame_plume(target_pos, 18 if is_big else 10, is_big)
		elif is_big:
			_spawn_sparks(target_pos, col, 14)
	elif "Power" in card.tags:
		_spawn_ring(target_pos, Color(1.0, 0.88, 0.45), 118.0, 0.52, 3.0)
		_spawn_sparks(target_pos, Color(1.0, 0.9, 0.5), 16)
	elif is_big:
		_spawn_sparks(target_pos, col, 10)

func play_explosion_fx(pos: Vector2, radius: float = 136.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_spawn_ring(pos, Color(1.0, 0.42, 0.12), radius, 0.42, 6.5)
	_spawn_ring(pos, Color(1.0, 0.88, 0.34), radius * 0.68, 0.28, 4.0)
	_spawn_flame_plume(pos, 32, true)
	_spawn_smoke_burst(pos, 14)
	_spawn_light_flash(pos, Color(1.0, 0.58, 0.18), 1.85, 3.2, 0.34)

func _play_signature_preset(preset: String, pos: Vector2, col: Color) -> void:
	_spawn_light_flash(pos, col.lightened(0.2), 1.45, 2.6, 0.30)
	match preset:
		"twin_slash":
			_spawn_slash(pos, col, true)
			_spawn_slash(pos, col.lightened(0.25), true, -1.0)
			_spawn_ring(pos, col, 86.0, 0.30, 3.5)
			_spawn_sparks(pos, col, 16)
		"flame_nova":
			_spawn_ring(pos, Color(1.0, 0.45, 0.14), 134.0, 0.44, 5.5)
			_spawn_ring(pos, Color(1.0, 0.82, 0.25), 88.0, 0.32, 3.5)
			_spawn_flame_plume(pos, 28, true)
			_spawn_smoke_burst(pos, 10)
		"fire_ring":
			_spawn_ring(pos, Color(1.0, 0.35, 0.10), 152.0, 0.52, 7.0)
			_spawn_ring(pos, Color(1.0, 0.78, 0.22), 112.0, 0.42, 4.0)
			_spawn_flame_plume(pos, 32, true)
			_spawn_smoke_burst(pos, 12)
		"seismic_slam":
			_spawn_ring(pos, col.lightened(0.2), 140.0, 0.46, 6.5)
			_spawn_fissures(pos, Color(0.92, 0.82, 0.66), 7, 94.0)
			_spawn_smoke_burst(pos, 12)
			_spawn_sparks(pos, Color(0.92, 0.84, 0.68), 18)
		"thorn_crown":
			_spawn_ring(pos, Color(0.95, 0.62, 0.30), 104.0, 0.42, 4.5)
			_spawn_ring(pos, Color(1.0, 0.90, 0.52), 72.0, 0.32, 3.0)
			_spawn_shards(pos, Color(1.0, 0.78, 0.38), 12)
		"shield_dome":
			_spawn_ring(pos, Color(0.45, 0.86, 1.0), 108.0, 0.45, 5.0)
			_spawn_ring(pos, Color(0.75, 0.94, 1.0), 68.0, 0.30, 3.0)
			_spawn_light_flash(pos, Color(0.45, 0.88, 1.0), 1.25, 2.2, 0.32)
		"silk_spiral":
			_spawn_ring(pos, Color(0.96, 0.42, 0.82), 96.0, 0.38, 3.5)
			_spawn_slash(pos, Color(0.98, 0.55, 0.88), true)
			_spawn_sparks(pos, Color(0.98, 0.68, 0.92), 18)
		"mirror_shatter":
			_spawn_ring(pos, Color(0.36, 0.92, 0.80), 110.0, 0.38, 4.0)
			_spawn_slash(pos, Color(0.72, 1.0, 0.95), true)
			_spawn_slash(pos, Color(0.36, 0.92, 0.80), true, -1.0)
			_spawn_shards(pos, Color(0.76, 1.0, 0.96), 16)
		"gold_shower":
			_spawn_ring(pos, Color(1.0, 0.84, 0.22), 124.0, 0.44, 5.0)
			_spawn_gold_coins(pos, 18)
		"crown_flash":
			_spawn_ring(pos, Color(1.0, 0.90, 0.40), 132.0, 0.48, 5.5)
			_spawn_ring(pos, col.lightened(0.25), 94.0, 0.36, 3.5)
			_spawn_fissures(pos, Color(1.0, 0.92, 0.55), 6, 84.0)
			_spawn_sparks(pos, Color(1.0, 0.94, 0.58), 22)
		"crit_burst":
			_spawn_slash(pos, Color(1.0, 0.92, 0.55), true)
			_spawn_slash(pos, col.lightened(0.3), true, -1.0)
			_spawn_ring(pos, Color(1.0, 0.84, 0.30), 122.0, 0.40, 5.5)
			_spawn_sparks(pos, Color(1.0, 0.88, 0.42), 24)

func _spawn_light_flash(pos: Vector2, col: Color, peak_energy: float = 1.2, tex_scale: float = 2.2, dur: float = 0.26) -> void:
	var lt := PointLight2D.new()
	lt.texture = Unit.get_shared_radial_light_texture()
	lt.position = pos
	lt.color = col
	lt.energy = peak_energy
	lt.texture_scale = tex_scale
	add_child(lt)
	var tw := lt.create_tween()
	tw.tween_property(lt, "energy", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(lt.queue_free)

func _spawn_comet_projectile(from_pos: Vector2, to_pos: Vector2, col: Color, is_big: bool) -> void:
	var root := Node2D.new()
	root.position = from_pos
	root.z_index = 24
	add_child(root)

	var trail := CPUParticles2D.new()
	trail.amount = 22 if is_big else 14
	trail.lifetime = 0.28
	trail.local_coords = false
	trail.direction = Vector2.ZERO
	trail.spread = 180.0
	trail.gravity = Vector2(0, -15.0)
	trail.initial_velocity_min = 8.0
	trail.initial_velocity_max = 36.0
	trail.scale_amount_min = 3.0 if is_big else 2.2
	trail.scale_amount_max = 7.0 if is_big else 5.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.96, 0.78, 1.0), col.lightened(0.2), Color(col.r, col.g, col.b, 0.0)])
	trail.color_ramp = grad
	trail.emitting = true
	root.add_child(trail)

	var lt := PointLight2D.new()
	lt.texture = Unit.get_shared_radial_light_texture()
	lt.color = col.lightened(0.25)
	lt.energy = 1.1 if is_big else 0.75
	lt.texture_scale = 1.4 if is_big else 1.0
	root.add_child(lt)

	var mid := (from_pos + to_pos) * 0.5 + Vector2(0, -48.0 if is_big else -32.0)
	var tw := root.create_tween()
	tw.tween_method(func(t: float):
		var a := from_pos.lerp(mid, t)
		var b := mid.lerp(to_pos, t)
		root.position = a.lerp(b, t)
	, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		trail.emitting = false
		lt.energy = 0.0
	)
	tw.tween_interval(0.30)
	tw.tween_callback(root.queue_free)

func _spawn_lightning_beam(from_pos: Vector2, to_pos: Vector2, col: Color, is_big: bool) -> void:
	var outer := Line2D.new()
	outer.width = 7.5 if is_big else 4.5
	outer.default_color = col.lightened(0.2)
	outer.z_index = 24
	var inner := Line2D.new()
	inner.width = 2.6 if is_big else 1.8
	inner.default_color = Color(1.0, 0.98, 0.92, 0.95)
	inner.z_index = 25

	var dir := to_pos - from_pos
	var perp := Vector2(-dir.y, dir.x).normalized()
	var segs := 8
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var pt := from_pos.lerp(to_pos, t)
		if i > 0 and i < segs:
			pt += perp * randf_range(-16.0, 16.0)
		outer.add_point(pt)
		inner.add_point(pt)
	add_child(outer)
	add_child(inner)
	var tw := create_tween()
	tw.tween_property(outer, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(inner, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func():
		if is_instance_valid(outer):
			outer.queue_free()
		if is_instance_valid(inner):
			inner.queue_free()
	)

func _spawn_flame_plume(pos: Vector2, count: int, is_big: bool) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.78
	p.amount = count
	p.lifetime = 0.52 if is_big else 0.38
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 24.0 if is_big else 14.0
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.gravity = Vector2(0, -85.0)
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 155.0 if is_big else 105.0
	p.scale_amount_min = 3.5
	p.scale_amount_max = 9.0 if is_big else 6.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.96, 0.65, 1.0), Color(1.0, 0.52, 0.12, 0.95), Color(0.82, 0.14, 0.05, 0.55), Color(0.15, 0.06, 0.05, 0.0)])
	p.color_ramp = grad
	p.emitting = true
	p.z_index = 22
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.75)
	tw.tween_callback(p.queue_free)

func _spawn_smoke_burst(pos: Vector2, count: int) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = count
	p.lifetime = 0.65
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 18.0
	p.direction = Vector2(0, -1)
	p.spread = 110.0
	p.gravity = Vector2(0, -28.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 76.0
	p.scale_amount_min = 6.0
	p.scale_amount_max = 13.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.28, 0.24, 0.26, 0.65), Color(0.16, 0.14, 0.16, 0.35), Color(0.1, 0.09, 0.11, 0.0)])
	p.color_ramp = grad
	p.emitting = true
	p.z_index = 20
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.85)
	tw.tween_callback(p.queue_free)

func _spawn_shards(pos: Vector2, col: Color, count: int) -> void:
	for _i in range(count):
		var s := _ShardNode.new()
		s.position = pos
		s.shard_color = col
		var ang := randf() * TAU
		s.vel = Vector2(cos(ang), sin(ang)) * randf_range(110.0, 260.0) + Vector2(0, -45.0)
		s.spin = randf_range(-11.0, 11.0)
		s.shard_size = randf_range(7.0, 14.0)
		s.z_index = 23
		add_child(s)

func _spawn_gold_coins(pos: Vector2, count: int) -> void:
	for _i in range(count):
		var c := _CoinNode.new()
		c.position = pos + Vector2(randf_range(-20, 20), randf_range(-24, 6))
		c.vel = Vector2(randf_range(-125.0, 125.0), randf_range(-220.0, -90.0))
		c.spin_spd = randf_range(9.0, 17.0)
		c.z_index = 23
		add_child(c)

func _spawn_fissures(pos: Vector2, col: Color, count: int, max_len: float) -> void:
	var f := _FissureNode.new()
	f.position = pos
	f.fissure_color = col
	f.max_len = max_len
	f.init_rays(count)
	f.z_index = 18
	add_child(f)

func _spawn_ring(pos: Vector2, col: Color, max_r: float, duration: float, width: float) -> void:
	var n := _RingNode.new()
	n.position = pos
	n.ring_color = col
	n.max_radius = max_r
	n.line_width = width
	n.duration = duration
	add_child(n)

func _spawn_slash(pos: Vector2, col: Color, heavy: bool, flip_x: float = 1.0) -> void:
	var n := _CrescentSlashNode.new()
	n.position = pos
	n.scale.x = flip_x
	n.slash_color = col.lightened(0.28)
	n.radius = 68.0 if heavy else 46.0
	n.thickness = 14.0 if heavy else 8.5
	n.duration = 0.24 if heavy else 0.16
	n.z_index = 23
	add_child(n)

func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var angle := randf() * TAU
		var speed := randf_range(70.0, 190.0)
		var spark := ColorRect.new()
		spark.color = col.lightened(randf_range(0.15, 0.5))
		var sz := randf_range(4.0, 7.5)
		spark.size = Vector2(sz, sz)
		spark.position = pos - spark.size * 0.5
		spark.pivot_offset = spark.size * 0.5
		spark.rotation = randf() * TAU
		add_child(spark)
		var dest := pos + Vector2(cos(angle), sin(angle)) * speed * 0.42 + Vector2(0, -24.0)
		var tw := create_tween()
		tw.tween_property(spark, "position", dest, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spark, "modulate:a", 0.0, 0.42)
		tw.tween_callback(spark.queue_free)

class _RingNode extends Node2D:
	var ring_color: Color = Color.WHITE
	var max_radius: float = 80.0
	var line_width: float = 3.0
	var duration: float = 0.32
	var _elapsed: float = 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _elapsed / maxf(0.01, duration)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var r := lerpf(16.0, max_radius, ease_t)
		var col := Color(ring_color.r, ring_color.g, ring_color.b, (1.0 - t) * 0.92)
		draw_arc(Vector2.ZERO, r, 0, TAU, 36, col, line_width * (1.0 - t * 0.5), true)

class _CrescentSlashNode extends Node2D:
	var slash_color: Color = Color.WHITE
	var radius: float = 60.0
	var thickness: float = 12.0
	var duration: float = 0.22
	var _elapsed: float = 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _elapsed / maxf(0.01, duration)
		var start_a := lerpf(-2.35, -0.55, maxf(0.0, (t - 0.28) * 1.45))
		var end_a := lerpf(-2.25, 0.85, minf(1.0, t * 2.1))
		if end_a <= start_a + 0.04:
			return
		var segs := 14
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			var a := lerpf(start_a, end_a, u)
			var taper := sin(u * PI)
			var w := thickness * taper * (1.0 - t * 0.45)
			var dir := Vector2(cos(a), sin(a))
			outer_pts.append(dir * (radius + w * 0.55))
			inner_pts.append(dir * (radius - w * 0.85))
		inner_pts.reverse()
		var poly := PackedVector2Array()
		poly.append_array(outer_pts)
		poly.append_array(inner_pts)
		var alpha := (1.0 - t) * 0.95
		draw_colored_polygon(poly, Color(slash_color.r, slash_color.g, slash_color.b, alpha))
		# Bright white-hot leading edge
		draw_polyline(outer_pts, Color(1.0, 0.98, 0.90, alpha * 0.9), 2.4, true)

class _ShardNode extends Node2D:
	var shard_color: Color = Color(0.75, 1.0, 0.95)
	var vel: Vector2 = Vector2.ZERO
	var spin: float = 6.0
	var shard_size: float = 10.0
	var _elapsed: float = 0.0
	var _dur: float = 0.52

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _dur:
			queue_free()
			return
		position += vel * delta
		vel.y += 280.0 * delta
		rotation += spin * delta
		queue_redraw()

	func _draw() -> void:
		var t := _elapsed / _dur
		var a := 1.0 - t
		var pts := PackedVector2Array([
			Vector2(0, -shard_size),
			Vector2(shard_size * 0.55, shard_size * 0.45),
			Vector2(-shard_size * 0.45, shard_size * 0.65),
		])
		draw_colored_polygon(pts, Color(shard_color.r, shard_color.g, shard_color.b, a * 0.88))
		draw_polyline(pts, Color(1.0, 1.0, 1.0, a), 1.4, true)

class _CoinNode extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var spin_spd: float = 12.0
	var _elapsed: float = 0.0
	var _dur: float = 0.68

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _dur:
			queue_free()
			return
		position += vel * delta
		vel.y += 540.0 * delta
		queue_redraw()

	func _draw() -> void:
		var t := _elapsed / _dur
		var a := 1.0 - maxf(0.0, (t - 0.55) / 0.45)
		var rx := maxf(1.5, absf(cos(_elapsed * spin_spd)) * 6.5)
		var ry := 6.5
		var pts := PackedVector2Array()
		for i in range(12):
			var ang := TAU * float(i) / 12.0
			pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(pts, Color(1.0, 0.84, 0.22, a))
		draw_polyline(pts, Color(1.0, 0.96, 0.68, a), 1.3, true)

class _FissureNode extends Node2D:
	var fissure_color: Color = Color(0.92, 0.82, 0.66)
	var max_len: float = 88.0
	var _rays: Array[PackedVector2Array] = []
	var _elapsed: float = 0.0
	var _dur: float = 0.56

	func init_rays(count: int) -> void:
		_rays.clear()
		for i in range(count):
			var base_a := TAU * float(i) / float(count) + randf_range(-0.22, 0.22)
			var pts := PackedVector2Array([Vector2.ZERO])
			var cur := Vector2.ZERO
			var steps := 4
			for s in range(1, steps + 1):
				var step_len := (max_len / float(steps)) * randf_range(0.8, 1.2)
				var ang := base_a + randf_range(-0.28, 0.28)
				cur += Vector2(cos(ang), sin(ang)) * step_len
				pts.append(cur)
			_rays.append(pts)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _elapsed / _dur
		var grow := minf(1.0, t * 4.0)
		var alpha := 1.0 - maxf(0.0, (t - 0.35) / 0.65)
		for ray in _rays:
			var count := maxi(2, int(ceil(float(ray.size()) * grow)))
			var sub := ray.slice(0, count)
			draw_polyline(sub, Color(0.12, 0.08, 0.06, alpha * 0.9), 4.2, true)
			draw_polyline(sub, Color(fissure_color.r, fissure_color.g, fissure_color.b, alpha * 0.95), 2.0, true)
