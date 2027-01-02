class_name BroadcastCamera
extends RefCounted

## 转播固定机位包：统一按 36 mm 全画幅、16:9 画幅换算焦距与竖直 FOV。
## 2026 决赛参考帧（1920x1080）：主转播为斜侧高位，台呢占画面宽约 80–85%。
const SENSOR_W := 36.0
const FRAME_W := 1920.0
const FRAME_H := 1080.0
const ASPECT := FRAME_W / FRAME_H
const HALF_V := SENSOR_W * 0.5 / ASPECT   # 10.125 mm
const OUTER_X := 1.906
const OUTER_Z := 1.011
const RAIL_TOP := 0.0395
const CORNER_MOUTH := 0.083
const SIDE_MOUTH := 0.087

static func fov_from_focal(focal: float) -> float:
	return rad_to_deg(2.0 * atan(HALF_V / maxf(0.1, focal)))

static func focal_from_fov(fov: float) -> float:
	return HALF_V / tan(deg_to_rad(maxf(0.05, fov)) * 0.5)

static func frame_height_at(dist: float, focal: float) -> float:
	return 2.0 * dist * tan(deg_to_rad(fov_from_focal(focal)) * 0.5)

static func frame_width_at(dist: float, focal: float) -> float:
	return frame_height_at(dist, focal) * ASPECT

static func cam_basis(position: Vector3, target: Vector3) -> Basis:
	return Basis.looking_at((target - position).normalized(), Vector3.UP)

static func project_x(point: Vector3, position: Vector3, basis: Basis, focal: float) -> float:
	var local: Vector3 = basis.inverse() * (point - position)
	if local.z >= -0.05:
		return NAN
	return (local.x / -local.z) * (focal / (SENSOR_W * 0.5))

static func table_cover(position: Vector3, target: Vector3, focal: float) -> float:
	var basis := cam_basis(position, target)
	var lo := INF
	var hi := -INF
	for x in [-OUTER_X, OUTER_X]:
		for z in [-OUTER_Z, OUTER_Z]:
			for y in [0.0, RAIL_TOP]:
				var v := project_x(Vector3(x, y, z), position, basis, focal)
				if is_nan(v):
					return INF
				lo = minf(lo, v)
				hi = maxf(hi, v)
	return (hi - lo) * 0.5

static func pose(position: Vector3, target: Vector3, focal: float) -> Dictionary:
	return {
		"position": position,
		"target": target,
		"fov": fov_from_focal(focal),
		"focal": focal,
	}

static func _solve_depth(focus: Vector3, height: float, target: Vector3, cover: float, focal: float, max_depth: float) -> float:
	var lo := 2.0
	var hi := max_depth
	for i in 40:
		var mid := (lo + hi) * 0.5
		if table_cover(Vector3(focus.x, height, focus.z - mid), target, focal) > cover:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5

## 比赛切镜用 WIDE：Stage72 实测参数——高 3.22 m、58 mm、距离 7.60 m，越过前排观众头顶。
static func wide(focus: Vector3, height: float = 3.22, cover: float = 0.83, focal: float = 58.0, max_depth: float = 9.2) -> Dictionary:
	var target := Vector3(focus.x, 0.02, focus.z)
	var depth := _solve_depth(focus, height, target, cover, focal, max_depth)
	var used_focal := focal
	var note := ""
	if depth >= max_depth - 0.03:
		depth = max_depth
		var flo := 18.0
		var fhi := focal
		for i in 40:
			var mid := (flo + fhi) * 0.5
			if table_cover(Vector3(focus.x, height, focus.z - depth), target, mid) > cover:
				fhi = mid
			else:
				flo = mid
		used_focal = (flo + fhi) * 0.5
		note = "venue-limited focal"
	var p := pose(Vector3(focus.x, height, focus.z - depth), target, used_focal)
	p["depth"] = depth
	p["note"] = note
	p["cover"] = table_cover(p["position"], target, used_focal)
	return p

## 袋口低机位：从袋口外侧沿袋口朝向回看台面，用于长台进袋切镜。
static func pocket(mouth: Vector3, outward: Vector3, height: float = 0.55, focal: float = 150.0, depth: float = 3.0, mouth_width: float = CORNER_MOUTH) -> Dictionary:
	var flat := Vector3(outward.x, 0.0, outward.z)
	if flat.length() < 0.001:
		flat = Vector3(0, 0, 1)
	flat = flat.normalized()
	var p := pose(Vector3(mouth.x, height, mouth.z) + flat * depth, mouth, focal)
	p["depth"] = depth
	p["cover"] = mouth_width / frame_width_at(depth, focal)
	return p

## 游戏中“转播画面”的固定机位（设置面板可切换，鼠标拖动/滚轮仍在选定机位上环绕缩放）。
static func fixed_presets() -> Array[Dictionary]:
	return [
		{
			"name": "主转播 · 斜侧高位",
			"position": Vector3(-2.45, 3.22, -7.60),
			"target": Vector3(0.0, 0.02, 0.0),
			"focal": 58.0,
			"lamp_visible": true,
		},
		{
			"name": "正侧高位 · 全景",
			"position": Vector3(-0.90, 3.35, -7.60),
			"target": Vector3(0.0, 0.02, 0.0),
			"focal": 58.0,
			"lamp_visible": true,
		},
		{
			"name": "反打转播 · 斜侧高位",
			"position": Vector3(-1.80, 3.22, 7.60),
			"target": Vector3(0.0, 0.02, 0.0),
			"focal": 58.0,
			"lamp_visible": true,
		},
		{
			"name": "端头高位 · 场馆",
			"position": Vector3(-5.80, 2.75, 0.0),
			"target": Vector3(0.0, 0.02, 0.0),
			"focal": 36.5,
			"lamp_visible": false,
		},
		{
			"name": "低机位 · 近台侧拍",
			"position": Vector3(-2.10, 1.05, -3.90),
			"target": Vector3(0.10, 0.10, 0.0),
			"focal": 62.0,
			"lamp_visible": false,
		},
		{
			"name": "袋口特写 · 中袋",
			"position": Vector3(0.0, 0.55, -3.735),
			"target": Vector3(0.0, 0.04, -0.935),
			"focal": 150.0,
			"lamp_visible": false,
		},
	]
