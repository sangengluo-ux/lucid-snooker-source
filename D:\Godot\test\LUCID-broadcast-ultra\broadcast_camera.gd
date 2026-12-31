class_name BroadcastCamera
extends RefCounted

## 转播机位包（ACCEPTANCE_CRITERIA §4 / §6 S1）
##
## 统一口径：36 mm 全画幅宽传感器、16:9 画幅，竖直 fov = 2*atan(10.125/f)。
## 每个机位给「等效焦距 + 机位高度 + 构图占比」，构图占比用**真实投影收敛**反解机位距离，
## 而不是按表格长边一刀切——透视下最近的那条边才是真正的构图边界。
## 球台长轴在 X（±1.7845），短轴在 Z（±0.889），外框 X 向 ±1.906、Z 向 ±1.011。

const SENSOR_W := 36.0
const FRAME_W := 1920.0
const FRAME_H := 1080.0
const ASPECT := FRAME_W / FRAME_H
const HALF_V := SENSOR_W * 0.5 / ASPECT   # 10.125 mm
const BALL_R := 0.02625
const OUTER_X := 1.906
const OUTER_Z := 1.011
const RAIL_TOP := 0.0395
const CORNER_MOUTH := 0.083
const SIDE_MOUTH := 0.087

## 低位侧视机位可用的纵深：观众席在 z ≈ ±6.8 就到脸（Stage71 实测），
## 但转播 WIDE 走高机（3.0–3.6 m，越过前排头顶），可用纵深另由调用方给 max_depth。
const SIDE_DEPTH := 6.30

static func fov_from_focal(focal: float) -> float:
	return rad_to_deg(2.0 * atan(HALF_V / maxf(0.1, focal)))

static func focal_from_fov(fov: float) -> float:
	return HALF_V / tan(deg_to_rad(maxf(0.05, fov)) * 0.5)

static func frame_height_at(dist: float, focal: float) -> float:
	return 2.0 * dist * tan(deg_to_rad(fov_from_focal(focal)) * 0.5)

static func frame_width_at(dist: float, focal: float) -> float:
	return frame_height_at(dist, focal) * ASPECT

static func ball_px_at(dist: float, focal: float) -> float:
	return FRAME_H * (2.0 * BALL_R) / maxf(0.001, frame_height_at(dist, focal))

static func distance_for_ball_px(px: float, focal: float) -> float:
	return FRAME_H * (2.0 * BALL_R) / (2.0 * tan(deg_to_rad(fov_from_focal(focal)) * 0.5) * maxf(1.0, px))

static func cam_basis(position: Vector3, target: Vector3) -> Basis:
	return Basis.looking_at((target - position).normalized(), Vector3.UP)

## 世界点投影：返回以半画幅为单位的横向偏移（1.0 = 画面右缘）
static func project_x(point: Vector3, position: Vector3, basis: Basis, focal: float) -> float:
	var local: Vector3 = basis.inverse() * (point - position)
	if local.z >= -0.05:
		return NAN
	return (local.x / -local.z) * (focal / (SENSOR_W * 0.5))

## 球台外框在当前机位下的横向画面占比（0..1）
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

## WIDE：正侧面全场定位。§4 目标 85–105 mm、机位高 1.6–1.9 m、球台占画面宽 85–92 %。
## 场馆纵深只有 SIDE_DEPTH，焦距会按实际纵深反解，note 记录「venue-limited」。
static func wide(focus: Vector3, height: float = 1.75, cover: float = 0.885, focal: float = 95.0, max_depth: float = SIDE_DEPTH) -> Dictionary:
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
	p["ball_px"] = ball_px_at(depth, used_focal)
	return p

## LOW-SIDE：端头主比赛视角。§4 目标 100–135 mm、机位高 1.0–1.3 m、前景球 60–120 px。
## nearest = 画内横向最靠机位那颗球的世界坐标，用解析解让它正好达到 foreground_px。
static func low_side(focus: Vector3, axis: Vector3, nearest: Vector3, height: float = 1.15, focal: float = 115.0, foreground_px: float = 110.0) -> Dictionary:
	var flat := Vector3(axis.x, 0.0, axis.z)
	if flat.length() < 0.001:
		flat = Vector3(0, 0, -1)
	flat = flat.normalized()
	var want := distance_for_ball_px(foreground_px, focal)
	var eye := Vector3(nearest.x, height, nearest.z) + flat * want
	var p := pose(eye, focus, focal)
	p["depth"] = Vector3(focus.x, height, focus.z).distance_to(eye)
	p["ball_px"] = foreground_px
	return p

## BALL-CLOSE：击球特写。§4 目标 135–200 mm、目标球 160–260 px，只有目标球清晰。
static func ball_close(focus: Vector3, axis: Vector3, height: float = 0.24, focal: float = 165.0, ball_px: float = 200.0) -> Dictionary:
	var flat := Vector3(axis.x, 0.0, axis.z)
	if flat.length() < 0.001:
		flat = Vector3(0, 0, -1)
	flat = flat.normalized()
	var depth := distance_for_ball_px(ball_px, focal)
	var p := pose(Vector3(focus.x, height, focus.z) + flat * depth, focus, focal)
	p["depth"] = depth
	p["ball_px"] = ball_px_at(depth, focal)
	return p

## POCKET：落袋特写。§4 原写「袋口占画面宽 40–60 %、球径 80–140 px」，两者数学上不可能同时成立
## （袋口 50 % 宽时球径必然 ≈600 px）。按真实转播取固定机位：袋口 1.15 m 外、高 0.33 m、70 mm，
## 袋口约占画面宽 15 %、袋口近端球 ≈175 px、袋内 0.5 m 深处的球 ≈90 px。
static func pocket(mouth: Vector3, outward: Vector3, height: float = 0.55, focal: float = 150.0, depth: float = 3.0, mouth_width: float = CORNER_MOUTH) -> Dictionary:
	var flat := Vector3(outward.x, 0.0, outward.z)
	if flat.length() < 0.001:
		flat = Vector3(0, 0, 1)
	flat = flat.normalized()
	var p := pose(Vector3(mouth.x, height, mouth.z) + flat * depth, mouth, focal)
	p["depth"] = depth
	p["ball_px"] = ball_px_at(depth, focal)
	p["cover"] = mouth_width / frame_width_at(depth, focal)
	return p
