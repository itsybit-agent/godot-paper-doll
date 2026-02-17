class_name SpringyLimb
extends Node
## Attaches to a Sprite2D to give it springy secondary motion
## Follows a target rotation with spring physics

@export var target_node: Node2D  ## The node whose rotation we follow (usually parent)
@export var stiffness: float = 15.0  ## Higher = snappier, lower = wobblier
@export var damping: float = 0.8  ## 0-1, higher = less oscillation
@export var use_local_target: bool = true  ## Follow target's local or global rotation

## Gravity (for ragdoll)
@export var gravity_enabled: bool = false
@export var gravity_strength: float = 5.0  ## How much gravity pulls rotation down

## Limits
@export var max_velocity: float = 20.0  ## Clamp velocity to prevent explosions

var velocity: float = 0.0
var target_rotation: float = 0.0
var _sprite: Sprite2D
var _base_rotation: float = 0.0  ## Original rotation offset from parent


func _ready() -> void:
	# Get the sprite we're attached to
	_sprite = get_parent() as Sprite2D
	if not _sprite:
		push_error("SpringyLimb must be child of Sprite2D")
		return
	
	_base_rotation = _sprite.rotation
	target_rotation = _base_rotation
	
	# Default target to parent if not set
	if not target_node and _sprite.get_parent() is Node2D:
		target_node = _sprite.get_parent()


func _physics_process(delta: float) -> void:
	if not _sprite:
		return
	
	# Calculate spring force toward target
	var current := _sprite.rotation
	var diff := target_rotation - current
	
	# Wrap angle difference to [-PI, PI]
	while diff > PI:
		diff -= TAU
	while diff < -PI:
		diff += TAU
	
	# Spring acceleration
	var acceleration := diff * stiffness
	
	# Add gravity if enabled (pulls toward +rotation = hanging down)
	if gravity_enabled:
		# Get world "down" direction influence
		var world_rot := _sprite.global_rotation
		var gravity_target := PI * 0.5  # Pointing down
		var gravity_diff := gravity_target - world_rot
		while gravity_diff > PI:
			gravity_diff -= TAU
		while gravity_diff < -PI:
			gravity_diff += TAU
		acceleration += gravity_diff * gravity_strength
	
	# Apply acceleration to velocity
	velocity += acceleration * delta
	
	# Damping
	velocity *= pow(damping, delta * 60.0)  # Frame-rate independent damping
	
	# Clamp velocity
	velocity = clampf(velocity, -max_velocity, max_velocity)
	
	# Apply velocity to rotation
	_sprite.rotation += velocity * delta


## Call this to set a new target (from animation)
func set_target(rot: float) -> void:
	target_rotation = rot


## Call this to add impulse (hit reaction, etc)
func add_impulse(amount: float) -> void:
	velocity += amount


## Call this to go ragdoll
func enable_ragdoll(gravity: float = 5.0) -> void:
	gravity_enabled = true
	gravity_strength = gravity
	stiffness = 2.0  # Very loose
	damping = 0.95  # Slow to settle


## Call this to return to normal
func disable_ragdoll() -> void:
	gravity_enabled = false
	stiffness = 15.0
	damping = 0.8
