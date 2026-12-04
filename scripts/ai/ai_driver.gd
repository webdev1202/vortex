extends RefCounted
## Racing AI. Drives a Vehicle through the same inputs the player uses:
## follows the track centreline with a lane offset, brakes for upcoming
## corners (curvature lookahead), uses nitro on straights, and moves over to
## pass slower cars ahead.

var car
var track
var skill := 0.94
var lane := 0.0
var lane_now := 0.0
var nitro_ok := true
var _stuck := 0.0

func think(delta: float, others: Array, scale: float) -> void:
	var n: int = track.count
	var sp: float = track.length / n
	var i: int = car.track_idx
	var spd: float = car.spd
	var look := int((10.0 + absf(spd) * 0.42) / sp) + 1
	var fwd := Vector3(-sin(car.yaw), 0.0, -cos(car.yaw))
	var right := Vector3(-fwd.z, 0.0, fwd.x)

	# Lane choice: keep own lane unless a slower car is right ahead.
	var want := lane
	var limit: float = track.half_width - 3.0
	for o in others:
		if o == car:
			continue
		var rel: Vector3 = o.position - car.position
		var ahead := rel.dot(fwd)
		if ahead > 2.0 and ahead < 24.0:
			var lat := rel.dot(right)
			if absf(lat) < 3.4 and o.spd < spd + 8.0:
				var side := -signf(lat)
				if absf(lat) < 0.3:
					side = 1.0 if car.lateral <= 0.0 else -1.0
				want = clampf(car.lateral + lat + side * 4.0, -limit, limit)
				break
	lane_now = move_toward(lane_now, want, 7.0 * delta)

	# Steering towards a lookahead point on the lane.
	var j := (i + look) % n
	var tgt: Vector3 = track.pts[j] + track.rights[j] * lane_now
	var ang := fwd.signed_angle_to(tgt - car.position, Vector3.UP)
	car.steer_in = clampf(-ang * 2.6, -1.0, 1.0)

	# Corner speed from the sharpest upcoming curvature.
	var curv := 0.0
	for k in [3, 6, 10, 15, 22]:
		var a := absf(track.tangents[i].signed_angle_to(track.tangents[(i + k) % n], Vector3.UP))
		curv = maxf(curv, a / (k * sp))
	var vmax: float = car.max_speed * skill * scale
	var vcorner: float = car.turn_rate * 0.52 / maxf(curv, 0.0004) * skill * scale
	var vt := clampf(minf(vmax, vcorner), 22.0, vmax)
	var over := spd - vt
	if over > 2.0 and not car.nitro_active:
		car.brake_in = clampf(over / 10.0, 0.2, 1.0)
		car.throttle_in = 0.0
	else:
		car.brake_in = 0.0
		car.throttle_in = 1.0
	car.nitro_in = nitro_ok and curv < 0.0012 and absf(car.steer_in) < 0.3 and car.nitro > 30.0 and spd > 25.0

	# Recovery if wedged against a wall.
	if not car.locked and absf(spd) < 3.0:
		_stuck += delta
		if _stuck > 2.0:
			car.yaw = track.yaw_at(i)
			car.spd = 8.0
			_stuck = 0.0
	else:
		_stuck = 0.0
