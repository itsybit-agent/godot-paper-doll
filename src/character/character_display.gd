class_name CharacterDisplay
extends Node2D
## Paper doll character display with hierarchical skeletal rig
## Pelvis → Torso → Arms (Upper → Lower → Hand → Weapon)

## Animation states
enum State { IDLE, ATTACK, HIT, DEATH, BLOCK }

@export var current_state: State = State.IDLE
@export var auto_idle: bool = true

## Scale variation
@export_range(0.85, 1.15) var height_scale: float = 1.0
@export_range(0.85, 1.15) var width_scale: float = 1.0

## Node references - hierarchical rig
@onready var root: Node2D = $Root
@onready var pelvis: Sprite2D = $Root/Pelvis
@onready var torso: Sprite2D = $Root/Pelvis/Torso
@onready var head: Sprite2D = $Root/Pelvis/Torso/Head
@onready var helm: Sprite2D = $Root/Pelvis/Torso/Head/Helm

# Right arm (weapon hand)
#@onready var shoulder_r: Sprite2D = $Root/Pelvis/Torso/ShoulderRight
@onready var upper_arm_r: Sprite2D = $Root/Pelvis/Torso/RightUpperArm
@onready var lower_arm_r: Sprite2D = $Root/Pelvis/Torso/RightUpperArm/RightLowerArm
@onready var hand_r: Sprite2D = $Root/Pelvis/Torso/RightUpperArm/RightLowerArm/RightHand
@onready var weapon: Sprite2D = $Root/Pelvis/Torso/RightUpperArm/RightLowerArm/RightHand/Weapon

# Left arm (shield hand)
#@onready var shoulder_l: Sprite2D = $Root/Pelvis/Torso/ShoulderLeft
@onready var upper_arm_l: Sprite2D = $Root/Pelvis/Torso/LeftUpperArm
@onready var lower_arm_l: Sprite2D = $Root/Pelvis/Torso/LeftUpperArm/LeftLowerArm
@onready var hand_l: Sprite2D = $Root/Pelvis/Torso/LeftUpperArm/LeftLowerArm/LeftHand
@onready var shield: Sprite2D = $Root/Pelvis/Torso/LeftUpperArm/LeftLowerArm/LeftHand/Shield

@onready var cape: Sprite2D = $Root/Pelvis/Torso/Cape

# Legs
@onready var upper_leg_l: Sprite2D = $Root/Pelvis/LeftUpperLeg
@onready var lower_leg_l: Sprite2D = $Root/Pelvis/LeftUpperLeg/LeftLowerLeg
@onready var foot_l: Sprite2D = $Root/Pelvis/LeftUpperLeg/LeftLowerLeg/LeftFoot
@onready var upper_leg_r: Sprite2D = $Root/Pelvis/RightUpperLeg
@onready var lower_leg_r: Sprite2D = $Root/Pelvis/RightUpperLeg/RightLowerLeg
@onready var foot_r: Sprite2D = $Root/Pelvis/RightUpperLeg/RightLowerLeg/RightFoot

## Store base rotations for animation
var _base_upper_arm_r_rot: float = 0.0
var _base_lower_arm_r_rot: float = 0.0
var _base_upper_arm_l_rot: float = 0.0
var _base_lower_arm_l_rot: float = 0.0
var _base_hand_r_rot: float = 0.0
var _base_hand_l_rot: float = 0.0
var _base_torso_rot: float = 0.0
var _base_torso_y: float = 0.0
var _base_head_rot: float = 0.0
# Legs
var _base_upper_leg_r_rot: float = 0.0
var _base_lower_leg_r_rot: float = 0.0
var _base_upper_leg_l_rot: float = 0.0
var _base_lower_leg_l_rot: float = 0.0

## Animation
var _idle_time: float = 0.0
var _base_root_y: float = 0.0
var _current_tween: Tween = null  # Track active tween to kill on new animation

## ============ SPRING PHYSICS ============
## Each limb has: target rotation, velocity, stiffness, damping
@export var use_springs: bool = true  ## Enable springy secondary motion

# Spring data: {node: {target, velocity, stiffness, damping, gravity}}
var _springs: Dictionary = {}

# Stiffness presets (higher = snappier) - need HIGH values for fast response
const SPRING_STIFF := 150.0   # Root/torso
const SPRING_MED := 100.0     # Upper limbs
const SPRING_LOOSE := 60.0    # Lower limbs  
const SPRING_FLOPPY := 30.0   # Hands/weapons
const SPRING_RAGDOLL := 8.0   # Death


## ============ LEG IK ============
## Plant feet and bend legs to reach them
@export var use_leg_ik: bool = false  ## Enable planted feet with IK

var _foot_anchor_l: Vector2  # World position where left foot should stay
var _foot_anchor_r: Vector2  # World position where right foot should stay
var _upper_leg_length: float = 0.0
var _lower_leg_length: float = 0.0
var _ik_initialized: bool = false


func _ready() -> void:
	_base_root_y = root.position.y
	root.scale = Vector2(width_scale, height_scale)
	
	# Store base rotations
	_base_torso_rot = torso.rotation
	_base_torso_y = torso.position.y
	_base_head_rot = head.rotation
	_base_upper_arm_r_rot = upper_arm_r.rotation
	_base_lower_arm_r_rot = lower_arm_r.rotation
	_base_hand_r_rot = hand_r.rotation
	_base_upper_arm_l_rot = upper_arm_l.rotation
	_base_lower_arm_l_rot = lower_arm_l.rotation
	_base_hand_l_rot = hand_l.rotation
	# Legs
	_base_upper_leg_r_rot = upper_leg_r.rotation
	_base_lower_leg_r_rot = lower_leg_r.rotation
	_base_upper_leg_l_rot = upper_leg_l.rotation
	_base_lower_leg_l_rot = lower_leg_l.rotation
	
	# Initialize spring system
	if use_springs:
		_init_springs()
	
	# Initialize leg IK
	if use_leg_ik:
		_init_leg_ik()
	
	if auto_idle:
		current_state = State.IDLE


func _init_springs() -> void:
	## Setup spring physics for each limb with appropriate stiffness
	# Format: _add_spring(node, stiffness, damping)
	# Higher damping = less overshoot (0.9+ = very damped)
	
	# Core body - stiff, well damped
	_add_spring(torso, SPRING_STIFF, 0.92)
	_add_spring(head, SPRING_MED, 0.88)
	
	# Right arm chain - gets looser toward tip, less damped for whip effect
	_add_spring(upper_arm_r, SPRING_MED, 0.88)
	_add_spring(lower_arm_r, SPRING_LOOSE, 0.85)
	_add_spring(hand_r, SPRING_FLOPPY, 0.82)
	
	# Left arm chain
	_add_spring(upper_arm_l, SPRING_MED, 0.88)
	_add_spring(lower_arm_l, SPRING_LOOSE, 0.85)
	_add_spring(hand_l, SPRING_FLOPPY, 0.82)
	
	# Legs - fairly stiff but with some give (skip if IK controls them)
	if not use_leg_ik:
		_add_spring(upper_leg_r, SPRING_MED, 0.9)
		_add_spring(lower_leg_r, SPRING_LOOSE, 0.88)
		_add_spring(upper_leg_l, SPRING_MED, 0.9)
		_add_spring(lower_leg_l, SPRING_LOOSE, 0.88)


func _add_spring(node: Node2D, stiffness: float, damping: float) -> void:
	_springs[node] = {
		"target": node.rotation,
		"velocity": 0.0,
		"stiffness": stiffness,
		"damping": damping,
		"gravity": 0.0  # For ragdoll
	}


func _process(delta: float) -> void:
	# Run idle animation FIRST (moves root/body)
	if current_state == State.IDLE:
		_animate_idle(delta)
	
	# Run spring physics
	if use_springs:
		_update_springs(delta)
	
	# Run leg IK LAST (solves for final hip positions, plants feet)
	if use_leg_ik and _ik_initialized and current_state != State.DEATH:
		_update_leg_ik()


func _update_springs(delta: float) -> void:
	## Update all spring-controlled limbs
	for node in _springs:
		var spring: Dictionary = _springs[node]
		var current_rot: float = node.rotation
		var target_rot: float = spring["target"]
		
		# Calculate difference (handle angle wrapping)
		var diff := target_rot - current_rot
		while diff > PI:
			diff -= TAU
		while diff < -PI:
			diff += TAU
		
		# Spring force toward target
		var acceleration = diff * spring["stiffness"]
		
		# Gravity (for ragdoll - pulls toward hanging down)
		if spring["gravity"] > 0:
			var world_rot = node.global_rotation
			var down_target := PI * 0.5  # Pointing down
			var grav_diff = down_target - world_rot
			while grav_diff > PI:
				grav_diff -= TAU
			while grav_diff < -PI:
				grav_diff += TAU
			acceleration += grav_diff * spring["gravity"]
		
		# Apply acceleration
		spring["velocity"] += acceleration * delta
		
		# Damping (frame-rate independent) - heavier damping to prevent overshoot
		spring["velocity"] *= pow(spring["damping"], delta * 60.0)
		
		# Clamp velocity to prevent wild spinning
		spring["velocity"] = clampf(spring["velocity"], -15.0, 15.0)
		
		# Calculate rotation change, also clamped
		var rot_change = spring["velocity"] * delta
		rot_change = clampf(rot_change, -0.5, 0.5)  # Max ~30° per frame
		
		# Apply to rotation
		node.rotation += rot_change
		
		# Keep rotation in reasonable range to prevent accumulation
		while node.rotation > PI:
			node.rotation -= TAU
		while node.rotation < -PI:
			node.rotation += TAU


func _set_spring_target(node: Node2D, target: float) -> void:
	## Set target rotation for a spring-controlled limb
	if node in _springs:
		_springs[node]["target"] = target


func _add_spring_impulse(node: Node2D, impulse: float) -> void:
	## Add instant velocity to a limb (for hits, etc)
	if node in _springs:
		_springs[node]["velocity"] += impulse


func _set_all_ragdoll(limb_gravity: float = 5.0) -> void:
	## Make all limbs go ragdoll with appropriate gravity per body part
	
	# If IK was controlling legs, add them to springs now for ragdoll
	if use_leg_ik:
		_add_spring(upper_leg_r, SPRING_RAGDOLL, 0.95)
		_add_spring(lower_leg_r, SPRING_RAGDOLL, 0.95)
		_add_spring(upper_leg_l, SPRING_RAGDOLL, 0.95)
		_add_spring(lower_leg_l, SPRING_RAGDOLL, 0.95)
	
	for node in _springs:
		_springs[node]["damping"] = 0.95
		
		# Core body parts stay connected (low/no gravity)
		# Limbs flop with full gravity
		if node == torso:
			_springs[node]["stiffness"] = SPRING_RAGDOLL * 2.5  # Stiffer - stays with pelvis
			_springs[node]["gravity"] = limb_gravity * 0.2
		elif node == head:
			_springs[node]["stiffness"] = SPRING_RAGDOLL * 1.5
			_springs[node]["gravity"] = limb_gravity * 0.4  # Head droops but controlled
		else:
			_springs[node]["stiffness"] = SPRING_RAGDOLL
			_springs[node]["gravity"] = limb_gravity  # Full gravity for limbs


func _reset_springs() -> void:
	## Reset all springs to normal stiffness and targets
	# Clear springs dict and reinitialize (removes ragdoll leg springs if IK is on)
	_springs.clear()
	_init_springs()
	for node in _springs:
		_springs[node]["velocity"] = 0.0
	
	# Reset targets to base rotations
	_set_spring_target(torso, _base_torso_rot)
	_set_spring_target(head, _base_head_rot)
	_set_spring_target(upper_arm_r, _base_upper_arm_r_rot)
	_set_spring_target(lower_arm_r, _base_lower_arm_r_rot)
	_set_spring_target(hand_r, _base_hand_r_rot)
	_set_spring_target(upper_arm_l, _base_upper_arm_l_rot)
	_set_spring_target(lower_arm_l, _base_lower_arm_l_rot)
	_set_spring_target(hand_l, _base_hand_l_rot)
	# Legs
	_set_spring_target(upper_leg_r, _base_upper_leg_r_rot)
	_set_spring_target(lower_leg_r, _base_lower_leg_r_rot)
	_set_spring_target(upper_leg_l, _base_upper_leg_l_rot)
	_set_spring_target(lower_leg_l, _base_lower_leg_l_rot)


## ============ LEG IK FUNCTIONS ============

func _init_leg_ik() -> void:
	## Measure bone lengths and store initial foot positions
	# Legs point DOWN, so the Y component of position is the bone length
	
	# Upper leg length = distance from hip to knee (lower_leg's position relative to upper_leg)
	_upper_leg_length = absf(lower_leg_l.position.y)
	
	# Lower leg length = distance from knee to foot (foot's position relative to lower_leg)
	_lower_leg_length = absf(foot_l.position.y)
	
	# Store initial foot world positions as anchors
	# Wait a frame for transforms to be ready
	await get_tree().process_frame
	_foot_anchor_l = foot_l.global_position
	_foot_anchor_r = foot_r.global_position
	
	_ik_initialized = true
	print("Leg IK initialized - upper: ", _upper_leg_length, " lower: ", _lower_leg_length)
	print("Foot anchors - L: ", _foot_anchor_l, " R: ", _foot_anchor_r)


func _get_foot_position_l() -> Vector2:
	## Get left foot world position (actual foot node)
	return foot_l.global_position


func _get_foot_position_r() -> Vector2:
	## Get right foot world position (actual foot node)
	return foot_r.global_position


func _update_leg_ik() -> void:
	## Solve IK for both legs to reach foot anchors
	_solve_leg_ik(upper_leg_l, lower_leg_l, foot_l, _foot_anchor_l, 1.0)
	_solve_leg_ik(upper_leg_r, lower_leg_r, foot_r, _foot_anchor_r, -1.0)


func _solve_leg_ik(upper_leg: Sprite2D, lower_leg: Sprite2D, foot: Sprite2D, foot_target: Vector2, bend_dir: float) -> void:
	## Apply IK solution to a leg
	var hip_pos := upper_leg.global_position
	
	var result := LegIK.solve(hip_pos, foot_target, _upper_leg_length, _lower_leg_length, bend_dir)
	
	# Legs point DOWN at rotation 0, but IK returns angles where 0 = RIGHT
	# So offset by -PI/2 to convert
	const LEG_OFFSET := -PI / 2
	
	# Convert world angles to local (relative to parent)
	var parent_angle = upper_leg.get_parent().global_rotation
	upper_leg.rotation = result["upper_angle"] - parent_angle + LEG_OFFSET
	
	# Lower leg angle is relative to upper leg
	lower_leg.rotation = result["lower_angle"]
	
	# Keep foot flat on ground (counter-rotate to cancel leg rotations)
	foot.global_rotation = 0.0


func plant_feet() -> void:
	## Re-plant feet at current positions (call after repositioning)
	if use_leg_ik:
		_foot_anchor_l = _get_foot_position_l()
		_foot_anchor_r = _get_foot_position_r()


func set_foot_anchors(left: Vector2, right: Vector2) -> void:
	## Manually set foot anchor positions (for stances, steps)
	_foot_anchor_l = left
	_foot_anchor_r = right


func reset_character() -> void:
	## Full reset - springs, position, equipment visibility
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	_reset_springs()
	
	# Reset transform
	root.position = Vector2(0, _base_root_y)
	root.rotation = 0.0
	modulate = Color.WHITE
	
	# Restore equipment visibility
	weapon.visible = true
	shield.visible = true
	
	# Re-plant feet if using IK
	if use_leg_ik:
		call_deferred("plant_feet")  # Deferred so transforms are updated first
	
	current_state = State.IDLE


func _animate_idle(delta: float) -> void:
	_idle_time += delta
	
	# Gentle bob from TORSO (not root) - keeps pelvis/hips stable for IK
	var bob := sin(_idle_time * PI) * 2.0
	torso.position.y = _base_torso_y - bob
	
	# Breathing - subtle torso scale
	var breath := sin(_idle_time * PI * 0.67) * 0.015
	torso.scale.y = 1.0 + breath
	torso.scale.x = 1.0 - breath * 0.5  # Slight expand on inhale
	
	# Head micro-movement (4s cycle)
	var head_tilt := sin(_idle_time * PI * 0.5) * 0.02  # radians
	head.rotation = head_tilt
	
	# Subtle arm sway (offset from bob)
	var arm_sway := sin(_idle_time * PI + 0.5) * 0.03
	upper_arm_r.rotation = _base_upper_arm_r_rot + arm_sway
	upper_arm_l.rotation = -arm_sway  # Opposite


func play_swing() -> void:
	# Kill any existing animation
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	current_state = State.ATTACK
	_current_tween = create_tween()
	var t := _current_tween
	
	if use_springs:
		# === SPRING-BASED ATTACK ===
		# We set targets instantly, springs handle the motion!
		
		# Wind up - pull back
		t.tween_callback(func():
			#_set_spring_target(torso, _base_torso_rot - 0.3)
			#_set_spring_target(upper_arm_r, _base_upper_arm_r_rot - 1.5)
			#_set_spring_target(lower_arm_r, _base_lower_arm_r_rot - 0.3)
			_add_spring_impulse(torso, 2.0)
			_add_spring_impulse(upper_arm_r, 10.0)
			_add_spring_impulse(lower_arm_r, 10.0)
			_add_spring_impulse(hand_r, 2.0)
		)
		t.tween_interval(0.25)  # Wait for wind-up
		
		# Strike! - snap targets forward
		t.tween_callback(func():
			#_set_spring_target(torso, _base_torso_rot + 0.4)
			#_set_spring_target(upper_arm_r, _base_upper_arm_r_rot + 2.2)
			#_set_spring_target(lower_arm_r, _base_lower_arm_r_rot + 1.5)
			_add_spring_impulse(torso, -4.0)
			_add_spring_impulse(upper_arm_r, -10.0)
			_add_spring_impulse(lower_arm_r, -15.0)
			_add_spring_impulse(hand_r, -8.0)
		)
		#t.tween_property(root, "position:x", 35.0, 0.1).set_ease(Tween.EASE_OUT)
		#t.tween_interval(0.2)  # Let springs overshoot
		
		# Return to neutral
		t.tween_callback(func():
			_set_spring_target(torso, _base_torso_rot)
			_set_spring_target(upper_arm_r, _base_upper_arm_r_rot)
			_set_spring_target(lower_arm_r, _base_lower_arm_r_rot)
		)
		#t.tween_property(root, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.35)  # Let springs settle
		
	else:
		# === DIRECT TWEEN (fallback) ===
		t.tween_property(torso, "rotation", _base_torso_rot - 0.3, 0.15)
		t.parallel().tween_property(upper_arm_r, "rotation", _base_upper_arm_r_rot - 1.5, 0.15)
		t.tween_property(root, "position:x", 35.0, 0.08).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(torso, "rotation", _base_torso_rot + 0.35, 0.08)
		t.parallel().tween_property(upper_arm_r, "rotation", _base_upper_arm_r_rot + 2.0, 0.08)
		t.tween_property(root, "position:x", 0.0, 0.2)
		t.parallel().tween_property(torso, "rotation", _base_torso_rot, 0.2)
		t.parallel().tween_property(upper_arm_r, "rotation", _base_upper_arm_r_rot, 0.2)
	
	t.tween_callback(func(): current_state = State.IDLE)


func play_stab() -> void:
	## Thrust weapon forward (dagger, spear, rapier)
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	current_state = State.ATTACK
	_current_tween = create_tween()
	var t := _current_tween
	
	if use_springs:
		# Pull back - coil for thrust
		t.tween_callback(func():
			_set_spring_target(torso, _base_torso_rot - 0.2)
			_set_spring_target(upper_arm_r, _base_upper_arm_r_rot + 0.5)  # Arm back
			_set_spring_target(lower_arm_r, _base_lower_arm_r_rot - 1.0)  # Elbow bent
		)
		t.tween_property(root, "position:x", -10.0, 0.1)
		t.tween_interval(0.15)
		
		# Thrust! - extend arm forward
		t.tween_callback(func():
			_set_spring_target(torso, _base_torso_rot + 0.25)
			_set_spring_target(upper_arm_r, _base_upper_arm_r_rot - 0.8)  # Arm forward
			_set_spring_target(lower_arm_r, _base_lower_arm_r_rot + 0.5)  # Arm extends
		)
		t.tween_property(root, "position:x", 40.0, 0.08).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.12)
		
		# Hold briefly at extension
		t.tween_interval(0.1)
		
		# Retract
		t.tween_callback(func():
			_set_spring_target(torso, _base_torso_rot)
			_set_spring_target(upper_arm_r, _base_upper_arm_r_rot)
			_set_spring_target(lower_arm_r, _base_lower_arm_r_rot)
		)
		t.tween_property(root, "position:x", 0.0, 0.2).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.2)
		
	else:
		t.tween_property(root, "position:x", -10.0, 0.1)
		t.tween_property(root, "position:x", 40.0, 0.08)
		t.tween_property(root, "position:x", 0.0, 0.2)
	
	t.tween_callback(func(): current_state = State.IDLE)


func play_hit() -> void:
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	current_state = State.HIT
	_current_tween = create_tween()
	var t := _current_tween
	
	# Flash red
	t.tween_property(self, "modulate", Color.RED, 0.05)
	t.tween_property(self, "modulate", Color.WHITE, 0.1)
	
	if use_springs:
		# Add impulse to all limbs (shockwave!)
		t.tween_callback(func():
			_add_spring_impulse(torso, -8.0)
			_add_spring_impulse(head, -10.0)
			_add_spring_impulse(upper_arm_r, 10.0)
			_add_spring_impulse(lower_arm_r, -15.0)
			_add_spring_impulse(hand_r, -8.0)
			_add_spring_impulse(upper_arm_l, 10.0)
			_add_spring_impulse(lower_arm_l, -12.0)
			_add_spring_impulse(hand_l, 15.0)
			# Legs buckle slightly
			_add_spring_impulse(upper_leg_r, 3.0)
			_add_spring_impulse(lower_leg_r, 5.0)
			_add_spring_impulse(upper_leg_l, 3.0)
			_add_spring_impulse(lower_leg_l, 5.0)
		)
		
		# Body recoils
		t.tween_property(root, "position:x", -20.0, 0.08)
		
		# Shake
		#for i in 4:
			#var offset := 8.0 if i % 2 == 0 else -8.0
			#t.tween_property(root, "position:x", -15.0 + offset, 0.03)
		
		# Return (springs settle automatically)
		t.tween_property(root, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.2)  # Let springs settle
		
	else:
		# Direct tween fallback
		t.tween_property(root, "position:x", -20.0, 0.08)
		t.parallel().tween_property(torso, "rotation", _base_torso_rot - 0.3, 0.08)
		for i in 4:
			var offset := 8.0 if i % 2 == 0 else -8.0
			t.tween_property(root, "position:x", -15.0 + offset, 0.03)
		t.tween_property(root, "position:x", 0.0, 0.2)
		t.parallel().tween_property(torso, "rotation", _base_torso_rot, 0.2)
	
	t.tween_callback(func(): current_state = State.IDLE)


func play_death() -> void:
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	current_state = State.DEATH
	_current_tween = create_tween()
	var t := _current_tween
	
	# Drop weapon and shield immediately
	_drop_equipment()
	
	if use_springs:
		# Go ragdoll! All limbs become floppy
		t.tween_callback(func():
			_set_all_ragdoll(8.0)  # Gravity pulls limbs down
			# Add impulse - the "hit" that kills
			_add_spring_impulse(torso, -5.0)
			_add_spring_impulse(head, -8.0)
			_add_spring_impulse(upper_arm_r, 6.0)
			_add_spring_impulse(upper_arm_l, 5.0)
			_add_spring_impulse(lower_arm_r, 8.0)
			_add_spring_impulse(lower_arm_l, 7.0)
			# Legs collapse
			_add_spring_impulse(upper_leg_r, 4.0)
			_add_spring_impulse(upper_leg_l, 3.0)
			_add_spring_impulse(lower_leg_r, 6.0)
			_add_spring_impulse(lower_leg_l, 5.0)
		)
		
		# Body falls
		#t.tween_property(root, "rotation", 0.90, 0.5).set_ease(Tween.EASE_IN)
		t.tween_property(root, "rotation", PI / 2, 0.7).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(root, "position:y", _base_root_y + 10.0, 0.6).set_ease(Tween.EASE_IN)
		
		# Let ragdoll settle
		t.tween_interval(0.5)
		
		# Signal death complete (no auto-fade - let game manager decide)
		t.tween_callback(func(): death_finished.emit())
		
	else:
		# Direct tween fallback
		t.tween_property(root, "rotation", 0.35, 0.4).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(root, "position:y", _base_root_y + 50.0, 0.5)
		t.parallel().tween_property(torso, "rotation", _base_torso_rot + 0.4, 0.4)
		t.parallel().tween_property(head, "rotation", 0.5, 0.4)
		t.tween_interval(0.3)
		t.tween_callback(func(): death_finished.emit())


func play_block() -> void:
	## Raise shield to block - left arm comes up defensively
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	
	current_state = State.BLOCK
	_current_tween = create_tween()
	var t := _current_tween
	
	if use_springs:
		# Raise shield arm quickly, brace body
		t.tween_callback(func():
			# Body braces - slight crouch/lean back
			#_set_spring_target(torso, _base_torso_rot - 0.15)
			#_set_spring_target(head, _base_head_rot - 0.1)  # Tuck chin
			# Left arm raises shield in front
			#_add_spring_impulse(upper_arm_l, 10.0)
			#_add_spring_impulse(lower_arm_l, -20.0)
			_set_spring_target(upper_arm_l, _base_upper_arm_l_rot + 0.7)  # Arm up
			_set_spring_target(lower_arm_l, _base_lower_arm_l_rot  - 1.8)  # Forearm angled
			_set_spring_target(hand_l, _base_hand_l_rot - 0.5)
			# Right arm pulls back slightly
			#_set_spring_target(upper_arm_r, _base_upper_arm_r_rot + 0.3)
		)
		#t.tween_property(root, "position:x", -8.0, 0.1)  # Step back slightly
		t.tween_interval(0.4)  # Hold block
		
		# Return to ready stance
		t.tween_callback(func():
			#_set_spring_target(torso, _base_torso_rot)
			#_set_spring_target(head, _base_head_rot)
			#_add_spring_impulse(upper_arm_l, -10.0)
			#_add_spring_impulse(lower_arm_l, 10.0)
			_set_spring_target(upper_arm_l, _base_upper_arm_l_rot)
			_set_spring_target(lower_arm_l, _base_lower_arm_l_rot)
			_set_spring_target(hand_l, _base_hand_l_rot)
			#_set_spring_target(upper_arm_r, _base_upper_arm_r_rot)
		)
		t.tween_property(root, "position:x", 0.0, 0.15)
		t.tween_interval(0.25)
		
	else:
		# Direct tween fallback
		t.tween_property(upper_arm_l, "rotation", _base_upper_arm_l_rot - 1.8, 0.12)
		t.parallel().tween_property(lower_arm_l, "rotation", _base_lower_arm_l_rot + 0.8, 0.12)
		t.tween_interval(0.4)
		t.tween_property(upper_arm_l, "rotation", _base_upper_arm_l_rot, 0.2)
		t.parallel().tween_property(lower_arm_l, "rotation", _base_lower_arm_l_rot, 0.2)
	
	t.tween_callback(func(): current_state = State.IDLE)


## ============ EQUIPMENT DROPPING ============

signal equipment_dropped(item_sprite: Sprite2D)  ## Emitted for each dropped item
signal death_finished  ## Emitted when death animation completes (body ready for loot/cleanup)

func _drop_equipment() -> void:
	## Drop weapon and shield - they detach and fall with gravity
	var items_to_drop: Array[Sprite2D] = []
	
	if weapon.visible and weapon.texture:
		items_to_drop.append(weapon)
	if shield.visible and shield.texture:
		items_to_drop.append(shield)
	
	for item in items_to_drop:
		_spawn_falling_item(item)
		item.visible = false  # Hide original


func _spawn_falling_item(original: Sprite2D) -> void:
	## Create a copy of the item that falls with physics
	var falling := Sprite2D.new()
	falling.texture = original.texture
	falling.global_position = original.global_position
	falling.global_rotation = original.global_rotation
	falling.scale = original.global_scale
	falling.z_index = -1  # Behind character
	
	# Add to scene (sibling of this CharacterDisplay)
	get_parent().add_child(falling)
	
	# Animate the fall
	var fall_tween := create_tween()
	fall_tween.set_parallel(true)
	
	# Random horizontal drift
	var drift := randf_range(-40.0, 40.0)
	var fall_dist := randf_range(80.0, 120.0)
	var spin := randf_range(-4.0, 4.0)  # Random spin (radians)
	var duration := randf_range(0.5, 0.8)
	
	# Fall with slight arc (ease in = accelerate like gravity)
	fall_tween.tween_property(falling, "position:y", falling.position.y + fall_dist, duration)\
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall_tween.tween_property(falling, "position:x", falling.position.x + drift, duration)
	fall_tween.tween_property(falling, "rotation", falling.rotation + spin, duration)
	
	# Bounce and settle
	fall_tween.chain().tween_property(falling, "position:y", falling.position.y + fall_dist - 10.0, 0.1)\
		.set_ease(Tween.EASE_OUT)
	fall_tween.tween_property(falling, "position:y", falling.position.y + fall_dist, 0.15)\
		.set_ease(Tween.EASE_IN)
	
	# No auto-fade - equipment stays on ground for looting
	equipment_dropped.emit(falling)


## Equipment visibility setters
func set_helm_visible(visible: bool) -> void:
	helm.visible = visible

func set_cape_visible(visible: bool) -> void:
	cape.visible = visible

func set_shield_visible(visible: bool) -> void:
	shield.visible = visible

func set_weapon_visible(visible: bool) -> void:
	weapon.visible = visible


## Texture setters (for actual art)
func set_head_texture(tex: Texture2D) -> void:
	head.texture = tex

func set_torso_texture(tex: Texture2D) -> void:
	torso.texture = tex

func set_weapon_texture(tex: Texture2D) -> void:
	weapon.texture = tex
