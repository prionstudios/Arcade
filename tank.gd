extends CharacterBody2D

const MENU_SCENE := "res://Hauptordner/main_menu.tscn"
const TANK_MENU_SCENE := "res://Hauptordner/Einzelne Games/TankBattle/tank_menue.tscn"

const SPRITE_UP_OFFSET := PI * 0.5

@export var move_speed: float = 210.0
@export var accel: float = 1600.0
@export var is_player: bool = true
@export var turret_turn_speed: float = 4.2
@export var fire_cooldown: float = 0.26
@export var shell_speed: float = 760.0
@export var shell_damage: int = 1
@export var max_hp: int = 5
@export var shell_scene: PackedScene
@export var ult_charge_per_sec: float = 15.0
@export var ult_charge_per_shot: float = 12.0

@export var recoil_kick: float = 15.5
@export var recoil_recovery: float = 12.0
@export var wheel_anim_speed: float = 0.14
@export var hull_sway_angle: float = 0.14
@export var hull_bob_amp: float = 3.5

var hp: int = 5:
	set(value):
		hp = maxi(0, value)
		leben = hp
var leben: int = 5
var max_leben: int = 5:
	set(value):
		max_leben = maxi(1, value)
		max_hp = max_leben

var ult_charge: float = 0.0:
	set(value):
		ult_charge = clampf(value, 0.0, 100.0)
		ult = ult_charge
		ult_prozent = ult_charge
		ult_ready = ult_charge >= 100.0
var ult: float = 0.0
var ult_prozent: float = 0.0
var ult_ready: bool = false

var _fire_timer: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT
var _hull_rot: float = 0.0
var _turret_draw_angle: float = 0.0
var _barrel_recoil: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _wheel_phase: float = 0.0
var _anim_time: float = 0.0
var _speed_ratio: float = 0.0
var _joystick_touch_index: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_vector: Vector2 = Vector2.ZERO
var _aim_touch_index: int = -1
var _aim_touch_pos: Vector2 = Vector2.ZERO
var _aim_active: bool = false
var _ai_timer: float = 0.0
var _ai_move_dir: Vector2 = Vector2.ZERO
var _ai_desired_aim: Vector2 = Vector2.RIGHT
var _last_arena_half_extent: float = 0.0
var _last_arena_center: Vector2 = Vector2.ZERO
var _last_wall_thickness: float = 0.0
var _arena_obstacles: Array = []

@onready var _visual_root: Node2D = get_node_or_null("VisualRoot") as Node2D
@onready var _body_node: Node2D = get_node_or_null("VisualRoot/Body") as Node2D
@onready var _turret_node: Node2D = get_node_or_null("VisualRoot/Turret") as Node2D
@onready var _muzzle_node: Marker2D = get_node_or_null("VisualRoot/Turret/Muzzle") as Marker2D


func _ready() -> void:
	if is_player:
		var cfg: Dictionary = TBConfig.eigener()
		var cfg_hp := int(cfg.get("leben", 5)) if not cfg.is_empty() else 5
		max_hp = maxi(5, cfg_hp) if cfg_hp <= 5 else cfg_hp
		max_leben = max_hp
		if not cfg.is_empty():
			shell_damage = maxi(1, int(cfg.get("schaden", shell_damage)))
			var cfg_speed := float(cfg.get("tempo", move_speed))
			if cfg_speed > 10.0:
				move_speed = cfg_speed
	else:
		max_hp = maxi(1, max_hp)
		max_leben = max_hp
	hp = max_hp
	leben = hp
	ult_charge = 0.0
	ult_ready = false
	_turret_draw_angle = _aim_dir.angle()
	rotation = 0.0
	if is_player:
		add_to_group("player")
	else:
		add_to_group("enemies")
	add_to_group("tanks")
	_ensure_visuals()
	_clamp_hud_buttons_to_viewport()
	_update_visual_transform(Vector2.ZERO)
	_setup_ai_behavior()


func _clamp_hud_buttons_to_viewport() -> void:
	if not is_player or not is_inside_tree():
		return
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			if ch is Node:
				stack.append(ch as Node)
		if n is Control:
			var ctrl := n as Control
			var low_name := ctrl.name.to_lower()
			if low_name.contains("fire") or low_name.contains("feuer") or low_name.contains("ult"):
				var sz := ctrl.size
				if sz.x <= 1.0 or sz.y <= 1.0:
					sz = ctrl.get_combined_minimum_size()
				ctrl.position = TBConfig.im_bildschirm_halten(ctrl.position, sz, vp_size, 24.0)


func _ensure_visuals() -> void:
	if _visual_root == null:
		_visual_root = Node2D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)
	if _body_node == null:
		_body_node = Node2D.new()
		_body_node.name = "Body"
		_visual_root.add_child(_body_node)
	if _turret_node == null:
		_turret_node = Node2D.new()
		_turret_node.name = "Turret"
		_visual_root.add_child(_turret_node)
	if _muzzle_node == null:
		_muzzle_node = Marker2D.new()
		_muzzle_node.name = "Muzzle"
		_muzzle_node.position = Vector2(0.0, -44.0)
		_turret_node.add_child(_muzzle_node)


func _draw() -> void:
	if is_player:
		TBConfig.zeichne(self, TBConfig.eigener())
	_draw_dynamic_tank_animations()


func _draw_dynamic_tank_animations() -> void:
	var hull_angle := _hull_rot - SPRITE_UP_OFFSET
	var sway := sin(_anim_time * 12.0) * hull_sway_angle * _speed_ratio
	var bob := cos(_anim_time * 24.0) * hull_bob_amp * _speed_ratio
	var stretch := 1.0 + sin(_anim_time * 12.0) * 0.06 * _speed_ratio
	var squash := 1.0 - sin(_anim_time * 12.0) * 0.06 * _speed_ratio

	# Animierte Reifen / Kettenglieder links & rechts an der Wanne
	draw_set_transform(Vector2.ZERO, hull_angle + sway, Vector2(stretch, squash))
	var wheel_x_positions := [-22.0, 22.0]
	for wx in wheel_x_positions:
		draw_rect(Rect2(wx - 5.0, -24.0, 10.0, 48.0), Color(0.12, 0.14, 0.18, 0.92), true)
		draw_rect(Rect2(wx - 5.0, -24.0, 10.0, 48.0), Color(0.75, 0.82, 0.92, 0.55), false, 1.5)
		var step_offset := fposmod(_wheel_phase, 12.0)
		for i in range(4):
			var wy := -20.0 + float(i) * 12.0 + step_offset - 6.0
			if wy >= -23.0 and wy <= 19.0:
				var col := Color(1.0, 0.82, 0.25, 0.85) if is_player else Color(1.0, 0.36, 0.36, 0.85)
				draw_rect(Rect2(wx - 4.0, wy, 8.0, 4.0), col, true)

	# Leichtes Wippen der Wanne
	draw_set_transform(Vector2.ZERO, hull_angle + sway, Vector2(stretch + bob * 0.015, squash - bob * 0.015))
	var body_col := Color(0.20, 0.65, 0.95, 0.22) if is_player else Color(0.95, 0.28, 0.28, 0.22)
	draw_rect(Rect2(-15.0, -20.0, 30.0, 40.0), body_col, true)

	# Turm zeigt in Schuss-/Zielrichtung; Recoil und Blitz laufen nur nach einem Schuss
	var aim_angle := _aim_dir.angle() if _aim_dir.length_squared() > 0.001 else _turret_draw_angle
	var turret_pos := Vector2.from_angle(aim_angle) * (-_barrel_recoil * 0.35)
	draw_set_transform(turret_pos, aim_angle, Vector2.ONE)

	var barrel_start_x := 10.0 - _barrel_recoil
	var barrel_len := 28.0
	var barrel_col := Color(0.88, 0.92, 0.98, 0.95) if is_player else Color(1.0, 0.55, 0.45, 0.95)
	var accent_col := Color(1.0, 0.82, 0.25, 0.95) if is_player else Color(1.0, 0.25, 0.25, 0.95)

	# Rohr-Schaft mit Rückstoß-Versatz
	draw_rect(Rect2(barrel_start_x, -4.5, barrel_len, 9.0), Color(0.16, 0.18, 0.24, 0.95), true)
	draw_rect(Rect2(barrel_start_x, -4.5, barrel_len, 9.0), barrel_col, false, 1.8)
	# Mündungsbremse
	draw_rect(Rect2(barrel_start_x + barrel_len - 5.0, -6.5, 6.0, 13.0), accent_col, true)

	# Turmkuppel
	draw_circle(Vector2.ZERO, 12.5, Color(0.22, 0.26, 0.34, 0.92))
	draw_arc(Vector2.ZERO, 12.5, 0.0, TAU, 24, barrel_col, 2.0)

	# Mündungsblitz ausschließlich direkt nach einem abgefeuerten Schuss
	if _muzzle_flash_timer > 0.0:
		var flash_scale := clampf(_muzzle_flash_timer / 0.08, 0.2, 1.2)
		var tip_x := barrel_start_x + barrel_len + 4.0
		draw_circle(Vector2(tip_x, 0.0), 11.0 * flash_scale, Color(1.0, 0.90, 0.35, 0.92))
		draw_circle(Vector2(tip_x + 5.0, 0.0), 6.0 * flash_scale, Color(1.0, 0.45, 0.15, 0.95))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _setup_ai_behavior() -> void:
	if is_player:
		return
	_ai_timer = randf_range(0.2, 0.45)
	var angles := [0.0, PI * 0.4, PI * 0.8, -PI * 0.4, -PI * 0.8, PI]
	_ai_move_dir = Vector2.from_angle(angles[randi() % angles.size()])
	_ai_desired_aim = _aim_dir


func _get_input_vector() -> Vector2:
	var vec := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		vec.x -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		vec.x += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		vec.y -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		vec.y += 1.0

	if _joystick_vector.length() > 0.05:
		vec += _joystick_vector

	if vec.length() > 1.0:
		vec = vec.normalized()
	return vec


func _add_ult_charge(amount: float) -> void:
	if not is_player or amount <= 0.0:
		return
	ult_charge = ult_charge + amount


func _drive_player_arena(delta: float) -> void:
	_add_ult_charge(ult_charge_per_sec * delta)
	var move_vec := _get_input_vector()
	velocity = TBConfig.freie_arena_fahrt(move_vec, velocity, move_speed, accel, delta)
	move_and_slide()

	var mouse_btn := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if mouse_btn or _aim_active:
		var mpos := get_global_mouse_position()
		var d := mpos - global_position
		if d.length_squared() > 1.0:
			_aim_dir = d.normalized()
	elif velocity.length_squared() > 16.0:
		_aim_dir = velocity.normalized()

	if _is_fire_or_ult_pressed() and _fire_timer <= 0.0:
		_fire_shell()


func _is_fire_or_ult_pressed() -> bool:
	if Input.is_action_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return true
	if InputMap.has_action("ult") and Input.is_action_pressed("ult"):
		return true
	if InputMap.has_action("ultimate") and Input.is_action_pressed("ultimate"):
		return true
	if InputMap.has_action("fire") and Input.is_action_pressed("fire"):
		return true
	return Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_R)


func trigger_ult_fire() -> void:
	if _fire_timer > 0.0:
		return
	if ult_ready or ult_charge >= 100.0:
		ult_charge = 0.0
		_fire_ult_salvo()
	else:
		_fire_shell()


func activate_ult() -> void:
	trigger_ult_fire()


func _fire_ult_salvo() -> void:
	var spread_angles := [-0.22, 0.0, 0.22]
	var base_aim := _aim_dir if _aim_dir.length_squared() > 0.01 else Vector2.RIGHT
	for ang in spread_angles:
		_aim_dir = base_aim.rotated(ang).normalized()
		_fire_shell(shell_damage + 1, false)
	_aim_dir = base_aim


func _get_player_target() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Node2D and is_instance_valid(p) and (p as Node2D).is_inside_tree():
			return p as Node2D
	return null


func _is_point_blocked_by_obstacle(pt: Vector2, pad: float = 24.0) -> bool:
	for obs in _arena_obstacles:
		if not (obs is Dictionary):
			continue
		var kind := String(obs.get("kind", "rect"))
		if kind == "circle":
			var c: Vector2 = obs.get("pos", Vector2.ZERO)
			var r: float = float(obs.get("radius", 0.0)) + pad
			if pt.distance_to(c) < r:
				return true
		else:
			var rect: Rect2 = obs.get("rect", Rect2())
			if rect.grow(pad).has_point(pt):
				return true
	return false


func _segment_hits_obstacle(from_pt: Vector2, to_pt: Vector2, pad: float = 22.0) -> bool:
	var dist := from_pt.distance_to(to_pt)
	var steps := maxi(1, int(ceil(dist / 16.0)))
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		if _is_point_blocked_by_obstacle(from_pt.lerp(to_pt, t), pad):
			return true
	return false


func _is_inside_arena(pt: Vector2, pad: float = 28.0) -> bool:
	if _last_arena_half_extent <= 0.0:
		return true
	var min_x := _last_arena_center.x - _last_arena_half_extent + pad
	var max_x := _last_arena_center.x + _last_arena_half_extent - pad
	var min_y := _last_arena_center.y - _last_arena_half_extent + pad
	var max_y := _last_arena_center.y + _last_arena_half_extent - pad
	return pt.x >= min_x and pt.x <= max_x and pt.y >= min_y and pt.y <= max_y


func _choose_safe_ai_move_dir(target_dir: Vector2) -> Vector2:
	var candidates: Array[Vector2] = []
	var base_ang := target_dir.angle() if target_dir.length_squared() > 0.001 else randf_range(-PI, PI)
	for i in range(16):
		var ang := base_ang + (float(i) * TAU / 16.0)
		candidates.append(Vector2.from_angle(ang))

	var best_dir := Vector2.ZERO
	var best_score := -999999.0
	for cand in candidates:
		var probe := global_position + cand * 68.0
		if not _is_inside_arena(probe, 30.0):
			continue
		if _is_point_blocked_by_obstacle(probe, 26.0):
			continue
		var score := cand.dot(target_dir) * 7.5 + randf_range(-2.0, 3.0)
		if _last_arena_half_extent > 0.0:
			var dx := absf(probe.x - _last_arena_center.x)
			var dy := absf(probe.y - _last_arena_center.y)
			var edge_margin := _last_arena_half_extent - maxf(dx, dy)
			if edge_margin < 56.0:
				score -= (56.0 - edge_margin) * 0.55
		if score > best_score:
			best_score = score
			best_dir = cand

	if best_dir == Vector2.ZERO:
		best_dir = Vector2.from_angle(randf_range(-PI, PI))
	return best_dir


func _unhandled_input(event: InputEvent) -> void:
	if not is_player:
		return
	var vp_size := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if TBConfig.ansicht == "frei" and TBConfig.ist_joystick_zone(st.position, vp_size) and _joystick_touch_index == -1:
				_joystick_touch_index = st.index
				_joystick_origin = st.position
				_joystick_vector = Vector2.ZERO
			elif _aim_touch_index == -1:
				_aim_touch_index = st.index
				_aim_touch_pos = st.position
				_aim_active = true
				_update_aim_from_screen_pos(st.position)
		else:
			if st.index == _joystick_touch_index:
				_joystick_touch_index = -1
				_joystick_vector = Vector2.ZERO
			if st.index == _aim_touch_index:
				_aim_touch_index = -1
				_aim_active = false
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joystick_touch_index:
			var delta := sd.position - _joystick_origin
			var dead_radius := 56.0
			if delta.length() > 4.0:
				_joystick_vector = (delta / dead_radius).limit_length(1.0)
			else:
				_joystick_vector = Vector2.ZERO
		elif sd.index == _aim_touch_index:
			_aim_touch_pos = sd.position
			_aim_active = true
			_update_aim_from_screen_pos(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_aim_active = mb.pressed
			if mb.pressed:
				_update_aim_from_screen_pos(mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if TBConfig.ansicht == "frei" and TBConfig.ist_joystick_zone(mb.position, vp_size):
				if mb.pressed:
					_joystick_origin = mb.position
					_joystick_vector = Vector2.ZERO
				else:
					_joystick_vector = Vector2.ZERO
			elif mb.pressed:
				_aim_active = true
				_update_aim_from_screen_pos(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if TBConfig.ansicht == "frei" and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and TBConfig.ist_joystick_zone(mm.position, vp_size):
			var delta := mm.position - _joystick_origin
			_joystick_vector = (delta / 56.0).limit_length(1.0)
		elif _aim_active or (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
			_update_aim_from_screen_pos(mm.position)


func _update_aim_from_screen_pos(screen_pos: Vector2) -> void:
	var world_pos := get_canvas_transform().affine_inverse() * screen_pos
	var delta := world_pos - global_position
	if delta.length_squared() > 1.0:
		_aim_dir = delta.normalized()


func _physics_process(delta: float) -> void:
	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)

	if is_player:
		_clamp_hud_buttons_to_viewport()
		_drive_player_arena(delta)
	else:
		_ai_timer -= delta
		var target := _get_player_target()
		var to_player := Vector2.ZERO
		var dist_to_player := 99999.0
		if target != null:
			to_player = target.global_position - global_position
			dist_to_player = to_player.length()

		if _ai_timer <= 0.0:
			_ai_timer = randf_range(0.32, 0.70)
			var desired_dir := Vector2.from_angle(randf_range(-PI, PI))
			if target != null and dist_to_player > 1.0:
				var to_p := to_player.normalized()
				var dodge_sign := 1.0 if ((get_instance_id() + int(Time.get_ticks_msec() / 350)) % 2 == 0) else -1.0
				var perp := Vector2(-to_p.y, to_p.x) * dodge_sign
				if dist_to_player < 170.0:
					desired_dir = (-to_p * 0.7 + perp * 0.75).normalized()
				elif dist_to_player > 420.0:
					desired_dir = (to_p * 0.8 + perp * 0.4).normalized()
				else:
					desired_dir = (perp * 0.85 + to_p * 0.35).normalized()

			_ai_move_dir = _choose_safe_ai_move_dir(desired_dir)

		if _ai_move_dir.length_squared() < 0.01:
			_ai_move_dir = _choose_safe_ai_move_dir(Vector2.from_angle(randf_range(-PI, PI)))

		if _ai_move_dir != Vector2.ZERO and (not _is_inside_arena(global_position + _ai_move_dir * 30.0, 28.0) or _is_point_blocked_by_obstacle(global_position + _ai_move_dir * 26.0, 24.0)):
			_ai_move_dir = _choose_safe_ai_move_dir(-_ai_move_dir)

		var ai_speed := maxf(120.0, move_speed * 0.82)
		velocity = velocity.move_toward(_ai_move_dir * ai_speed, accel * 0.95 * delta)
		move_and_slide()

		if get_slide_collision_count() > 0 or velocity.length() < 14.0:
			_ai_move_dir = _choose_safe_ai_move_dir(Vector2.from_angle(randf_range(-PI, PI)))

		if target != null and dist_to_player > 1.0:
			_ai_desired_aim = to_player.normalized()
			_aim_dir = Vector2.from_angle(lerp_angle(_aim_dir.angle(), _ai_desired_aim.angle(), minf(1.0, turret_turn_speed * 1.4 * delta)))
			var aim_diff := absf(wrapf(_ai_desired_aim.angle() - _aim_dir.angle(), -PI, PI))
			var clear_shot := not _segment_hits_obstacle(global_position, target.global_position, 18.0)
			if _fire_timer <= 0.0 and aim_diff < 0.28 and clear_shot:
				_fire_shell()

	_update_visual_transform(velocity)


func _berechne_fahrtrichtung_winkel(vel: Vector2, aktueller_winkel: float, dreh_tempo: float, delta: float) -> float:
	if vel.length_squared() <= 16.0:
		return aktueller_winkel
	var ziel_winkel := vel.angle() + SPRITE_UP_OFFSET
	var schritt := minf(1.0, maxf(1.0, dreh_tempo) * 3.2 * delta)
	return lerp_angle(aktueller_winkel, ziel_winkel, schritt)


func _update_visual_transform(vel: Vector2) -> void:
	_ensure_visuals()
	var dt := get_physics_process_delta_time()
	var speed := vel.length()
	var moving := vel.length_squared() > 16.0
	if moving:
		_wheel_phase += speed * dt * wheel_anim_speed
		_anim_time += dt
		if not _aim_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_aim_dir = vel.normalized()
	else:
		_anim_time += dt * 0.35

	_speed_ratio = clampf(speed / maxf(1.0, move_speed), 0.0, 1.35)
	_barrel_recoil = maxf(0.0, _barrel_recoil - recoil_recovery * 14.0 * dt)
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - dt)

	_hull_rot = _berechne_fahrtrichtung_winkel(vel, _hull_rot, turret_turn_speed, dt)
	rotation = 0.0
	if _body_node != null:
		_body_node.rotation = _hull_rot + sin(_anim_time * 12.0) * hull_sway_angle * _speed_ratio
		_body_node.position = Vector2(0.0, -_barrel_recoil * 0.2)
	if _turret_node != null:
		var target_turret_rot := _aim_dir.angle() + SPRITE_UP_OFFSET
		_turret_node.rotation = lerp_angle(_turret_node.rotation, target_turret_rot, minf(1.0, turret_turn_speed * 3.2 * dt))
		_turret_node.position = Vector2(0.0, _barrel_recoil * 0.55)

	var desired_turret_angle := _aim_dir.angle()
	_turret_draw_angle = lerp_angle(_turret_draw_angle, desired_turret_angle, minf(1.0, maxf(2.0, turret_turn_speed) * 4.5 * dt))
	queue_redraw()


func _fire_shell(override_damage: int = -1, grant_ult: bool = true) -> void:
	_fire_timer = fire_cooldown
	var parent_node := get_parent()
	if parent_node == null:
		return

	# Recoil und Mündungsblitz erst auslösen, wenn tatsächlich ein Schuss abgefeuert wird
	_barrel_recoil = recoil_kick
	_muzzle_flash_timer = 0.08
	if is_player and grant_ult:
		_add_ult_charge(ult_charge_per_shot)

	var aim := _aim_dir.normalized() if _aim_dir.length_squared() > 0.001 else Vector2.RIGHT
	_aim_dir = aim
	_turret_draw_angle = aim.angle()
	var muzzle_pos := global_position + aim * 36.0
	var dmg := override_damage if override_damage > 0 else (1 if not is_player else shell_damage)

	var shell: Node2D = null
	if shell_scene != null and is_player:
		var inst := shell_scene.instantiate()
		if inst is Node2D:
			shell = inst as Node2D
	if shell == null:
		shell = _create_fallback_shell()

	shell.global_position = muzzle_pos
	shell.rotation = aim.angle()
	if "direction" in shell:
		shell.set("direction", aim)
	if "speed" in shell:
		shell.set("speed", shell_speed)
	if "damage" in shell:
		shell.set("damage", dmg)
	if "shooter" in shell:
		shell.set("shooter", self)
	if "is_player_shell" in shell:
		shell.set("is_player_shell", is_player)
	if shell.has_method("setup"):
		shell.call("setup", aim, shell_speed, dmg, self, is_player)

	parent_node.add_child(shell)
	queue_redraw()


func _create_fallback_shell() -> Area2D:
	var area := Area2D.new()
	area.name = "Shell"
	area.monitoring = true
	area.monitorable = true
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7.0
	col.shape = shape
	area.add_child(col)
	var script := GDScript.new()
	script.source_code = """extends Area2D
var direction: Vector2 = Vector2.RIGHT
var speed: float = 760.0
var damage: int = 1
var shooter: Node = null
var is_player_shell: bool = true
var _life: float = 2.5
var _hit_done: bool = false
func setup(dir: Vector2, spd: float, dmg: int, src: Node, from_player: bool) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	speed = spd
	damage = maxi(1, dmg)
	shooter = src
	is_player_shell = from_player
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	if not _hit_done:
		for n in get_tree().get_nodes_in_group("tanks"):
			if n == shooter or not (n is Node2D):
				continue
			var t := n as Node2D
			if global_position.distance_to(t.global_position) <= 28.0:
				_apply_hit(t)
				return
	_life -= delta
	if _life <= 0.0:
		queue_free()
func _apply_hit(target: Node) -> void:
	if _hit_done or target == null or target == shooter:
		return
	if is_player_shell and target.is_in_group("player"):
		return
	if not is_player_shell and target.is_in_group("enemies"):
		return
	_hit_done = true
	if target.has_method("take_damage"):
		target.call("take_damage", damage, shooter)
	queue_free()
func _on_body_entered(body: Node) -> void:
	_apply_hit(body)
func _on_area_entered(area: Area2D) -> void:
	_apply_hit(area.get_parent())
"""
	script.reload()
	area.set_script(script)
	return area


func take_damage(amount: int, attacker: Node = null) -> void:
	if attacker == self or hp <= 0:
		return
	var dmg := 1 if not is_player else maxi(1, amount)
	hp = max(0, hp - dmg)
	if hp <= 0:
		queue_free()


func apply_arena_bounds(half_extent: float, center: Vector2, wall_thickness: float, obstacles: Array = []) -> void:
	_last_arena_half_extent = half_extent
	_last_arena_center = center
	_last_wall_thickness = wall_thickness
	_arena_obstacles = obstacles
	var min_x := center.x - half_extent + wall_thickness * 0.5 + 24.0
	var max_x := center.x + half_extent - wall_thickness * 0.5 - 24.0
	var min_y := center.y - half_extent + wall_thickness * 0.5 + 24.0
	var max_y := center.y + half_extent - wall_thickness * 0.5 - 24.0
	global_position = Vector2(
		clampf(global_position.x, min_x, max_x),
		clampf(global_position.y, min_y, max_y)
	)
