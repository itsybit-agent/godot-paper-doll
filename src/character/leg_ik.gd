class_name LegIK
extends RefCounted
## Simple 2-bone IK solver for legs
## Given hip and foot positions + bone lengths, calculates knee position and angles

## Solve 2-bone IK and return angles for upper and lower leg
## Returns: {upper_angle: float, lower_angle: float, reachable: bool}
static func solve(
	hip_pos: Vector2,
	foot_pos: Vector2,
	upper_length: float,
	lower_length: float,
	bend_direction: float = 1.0  # 1.0 = knee bends forward, -1.0 = backward
) -> Dictionary:
	
	var to_foot := foot_pos - hip_pos
	var dist := to_foot.length()
	
	# Clamp distance to reachable range
	var max_reach := upper_length + lower_length - 0.01
	var min_reach := absf(upper_length - lower_length) + 0.01
	var reachable := dist >= min_reach and dist <= max_reach
	
	dist = clampf(dist, min_reach, max_reach)
	
	# Angle from hip to foot (base angle)
	var angle_to_foot := to_foot.angle()
	
	# Law of cosines to find knee angle
	# c² = a² + b² - 2ab*cos(C)
	# cos(C) = (a² + b² - c²) / 2ab
	
	# Angle at hip (between upper leg and line to foot)
	var cos_hip := (upper_length * upper_length + dist * dist - lower_length * lower_length) / (2.0 * upper_length * dist)
	cos_hip = clampf(cos_hip, -1.0, 1.0)
	var angle_at_hip := acos(cos_hip)
	
	# Angle at knee (between upper and lower leg)
	var cos_knee := (upper_length * upper_length + lower_length * lower_length - dist * dist) / (2.0 * upper_length * lower_length)
	cos_knee = clampf(cos_knee, -1.0, 1.0)
	var angle_at_knee := acos(cos_knee)
	
	# Calculate final angles
	# Upper leg angle = angle to foot ± hip angle (depending on bend direction)
	var upper_angle := angle_to_foot + (angle_at_hip * bend_direction)
	
	# Lower leg angle is relative to upper leg
	# When leg is straight, knee angle = PI, lower leg continues same direction
	# As knee bends, lower leg rotates
	var lower_angle := PI - angle_at_knee
	if bend_direction < 0:
		lower_angle = -lower_angle
	
	return {
		"upper_angle": upper_angle,
		"lower_angle": lower_angle,
		"reachable": reachable,
		"knee_pos": hip_pos + Vector2.from_angle(upper_angle) * upper_length
	}


## Helper to get bone length from two points (for setup)
static func measure_bone(start: Vector2, end: Vector2) -> float:
	return start.distance_to(end)
