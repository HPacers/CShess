class_name PhysicsHelper
extends RefCounted
## Collision layers, ballistic traces with penetration and surface queries.

const LAYER_WORLD := 1
const LAYER_PENETRABLE := 2
const LAYER_HITBOX := 4
const LAYER_SMOKE := 8
const LAYER_PLAYER := 16

const MASK_SHOT := LAYER_WORLD | LAYER_PENETRABLE
const MASK_SHOT_AREAS := LAYER_WORLD | LAYER_PENETRABLE | LAYER_HITBOX


static func surface_of(body: Object) -> String:
	if body is Node and (body as Node).has_meta("surface"):
		return str((body as Node).get_meta("surface"))
	return "stone"


static func is_penetrable(body: Object) -> bool:
	if body is Node and (body as Node).has_meta("penetrable"):
		return bool((body as Node).get_meta("penetrable"))
	return false


static func ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, areas: bool = false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, [])
	query.collide_with_areas = areas
	query.collide_with_bodies = true
	return space.intersect_ray(query)


static func shot_trace(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, penetration: int) -> Dictionary:
	## Traces a bullet through world geometry, penetrating thin cover with damage loss.
	var result := {
		"end": to, "hit": false, "body": null, "normal": Vector3.UP,
		"penetrated": false, "damage_mult": 1.0, "surface": "stone"
	}
	var current := from
	var remaining := to - from
	var mult := 1.0
	var penetrated := false
	for bounce in 3:
		if remaining.length() < 0.05:
			break
		var hit := ray(space, current, current + remaining, MASK_SHOT, false)
		if hit.is_empty():
			result["end"] = current + remaining
			result["hit"] = false
			result["damage_mult"] = mult
			result["penetrated"] = penetrated
			return result
		var body: Object = hit.get("collider")
		result["hit"] = true
		result["body"] = body
		result["normal"] = hit.get("normal", Vector3.UP)
		result["surface"] = surface_of(body)
		if is_penetrable(body) and penetration > 0 and bounce < 2:
			penetrated = true
			var thin_loss := 0.45 - 0.1 * penetration
			mult *= clampf(1.0 - thin_loss, 0.25, 1.0)
			penetration -= 1
			current = (hit["position"] as Vector3) + remaining.normalized() * 0.08
			remaining = to - current
			continue
		result["end"] = hit["position"]
		result["damage_mult"] = mult
		result["penetrated"] = penetrated
		return result
	result["damage_mult"] = mult
	result["penetrated"] = penetrated
	return result


static func smoke_between(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var hit := ray(space, from, to, LAYER_SMOKE, true)
	return not hit.is_empty()


static func step_up_test(body: CharacterBody3D, motion: Vector3) -> bool:
	## Returns true when the blocked horizontal motion can be climbed as a step.
	if motion.length() < 0.001:
		return false
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position + Vector3(0.0, 0.25, 0.0)
	var params := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.0
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, from + motion.normalized() * 0.4 + Vector3(0.0, 0.45, 0.0))
	params.collision_mask = LAYER_WORLD | LAYER_PENETRABLE
	params.exclude = [body.get_rid()]
	var hits := space.intersect_shape(params, 1)
	return hits.is_empty()
