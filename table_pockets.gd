extends RefCounted
# Stage61：程序化重建袋口内衬（Collars）。
#
# 为什么整块重做：原资产把「皮革杯 + 网袋」焊成一件（266,188 verts / 520,384 tris，单 surface 单材质），
# 到袋口就变成一圈从台面升到 38mm 的绿布鼓包——实拍球台袋口里没有高于台面的东西。
# 台呢也没有开袋口（角袋凹口离角心只剩 2mm），所以外面再套一层袋喉必被网片穿破（Stage58 附一/附二两次失败）。
#
# 结构按实拍：口部轮廓直接取 Stage58 库边两端的库头 facing 点（与库头端面共面，天然无缝）→
#   1. 口部轮廓：两库头点连成口宽，沿「离台心方向」向库体后方 72mm（中袋按 45° 外撇成梯形）；
#   2. 皮革面：比台呢高 0.8mm，外扩 4.5mm 压住台呢切口，铺满口部到木框之间那段（真实球台就是深色皮革）；
#   3. 袋喉：从口部向下 195mm，边下边收，同时向库体后方偏，从「口」过渡到「圆袋」并封底；
#   4. 网眼交给着色器，不做开孔，避免透出背景。
# 6 个袋约 2.7k 顶点 / 5.2k 三角形，比原来 520k 面降两个数量级。

const Cushions: = preload("res://table_cushions.gd")

const EXT: = 0.056
const N_PTS: = 32
const RIM: = 0.0020
const LAT_PAD: = 0.010
const PLATE_PAD: = 0.0015
const RAIL_TOP: = 0.0392
const TOP_Y: = 0.0004
const SPLAY: = 0.40
# 袋喉：[y, blend 向圆袋过渡, 向库体后方偏移]
const THROAT: = [
	[ - 0.0020, 0.00, 0.0000], 
	[ - 0.0060, 0.45, 0.0010], 
	[ - 0.0120, 0.80, 0.0040], 
	[ - 0.0200, 0.92, 0.0080], 
	[ - 0.0300, 1.00, 0.0120], 
	[ - 0.0420, 1.00, 0.0160], 
	[ - 0.0600, 1.00, 0.0200], 
	[ - 0.0850, 1.00, 0.0240], 
	[ - 0.1200, 1.00, 0.0280], 
	[ - 0.1600, 1.00, 0.0310], 
	[ - 0.1950, 1.00, 0.0330], 
]
const RADII: = [0.0450, 0.0400, 0.0330, 0.0290, 0.0268, 0.0258, 0.0252, 0.0248, 0.0242, 0.0236, 0.0230]


static func build(hl: float, hw: float, corner_gap: float, side_gap: float) -> ArrayMesh:

	var facs: = Cushions.facings(hl, hw, corner_gap, side_gap)
	if facs.size() < 12:
		return null
	var centers: = []
	for sx in [1.0, - 1.0]:
		for sz in [1.0, - 1.0]:
			centers.append([Vector2(sx * hl, sz * hw), true])
	centers.append([Vector2(0.0, hw), false])
	centers.append([Vector2(0.0, - hw), false])
	var verts: = PackedVector3Array()
	var idx: = PackedInt32Array()
	for item in centers:
		var c: Vector2 = item[0]
		var is_corner: bool = item[1]
		var ranked: = []
		for f in facs:
			var tip: Vector2 = f["tip"]
			ranked.append([tip.distance_to(c), f])
		ranked.sort_custom(func(p, q): return p[0] < q[0])
		if not _add_pocket(verts, idx, c, ranked[0][1], ranked[1][1], is_corner):
			return null
	if verts.is_empty() or idx.is_empty():
		return null
	var normals: = PackedVector3Array()
	normals.resize(verts.size())
	for i in verts.size():
		normals[i] = Vector3.ZERO
	for t in range(0, idx.size(), 3):
		var a: = verts[idx[t]]
		var b: = verts[idx[t + 1]]
		var d: = verts[idx[t + 2]]
		var n: = (b - a).cross(d - a)
		normals[idx[t]] += n
		normals[idx[t + 1]] += n
		normals[idx[t + 2]] += n
	for i in verts.size():
		var n: = normals[i]
		normals[i] = n.normalized() if n.length_squared() > 0.0 else Vector3.UP
	var mesh: = ArrayMesh.new()
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("[pockets] proc verts=%d tris=%d" % [verts.size(), idx.size() / 3])
	return mesh


static func _sample_quad(q: Array) -> PackedVector2Array:
	# 沿四边形周长按弧长均匀取 N_PTS 点：6 个袋环点一一对应，环间插值不扭
	var total: = 0.0
	var cum: Array[float] = [0.0]
	for i in q.size():
		var a: Vector2 = q[i]
		var b: Vector2 = q[(i + 1) % q.size()]
		total += a.distance_to(b)
		cum.append(total)
	var out: = PackedVector2Array()
	for i in N_PTS:
		var s: = total * float(i) / float(N_PTS)
		var e: = 1
		while e < cum.size() - 1 and cum[e] < s:
			e += 1
		var a2: Vector2 = q[(e - 1) % q.size()]
		var b2: Vector2 = q[e % q.size()]
		var l: float = cum[e] - cum[e - 1]
		var t: float = 0.0 if l < 0.000000001 else (s - cum[e - 1]) / l
		out.append(a2.lerp(b2, t))
	return out


static func _add_pocket(verts: PackedVector3Array, idx: PackedInt32Array, c: Vector2, fa: Dictionary, fb: Dictionary, is_corner: bool) -> bool:

	var ta: Vector2 = fa["tip"]
	var tb: Vector2 = fb["tip"]
	if ta.distance_to(tb) < 0.02:
		return false
	# 口线方向 lateral 与实际「离台心」方向 away；dn 取 away 垂直于口线的分量（永远朝库体后方）
	var lateral: = (tb - ta).normalized()
	var away: = c.normalized()
	var dn: = away - lateral * away.dot(lateral)
	if dn.length() < 0.0001:
		return false
	dn = dn.normalized()
	var sp: = 0.0 if is_corner else SPLAY
	var quad: = [
		ta, 
		ta + dn * EXT - lateral * (sp * EXT) * signf((ta - c).dot(lateral)), 
		tb + dn * EXT + lateral * (sp * EXT) * signf((tb - c).dot(lateral)), 
		tb, 
	]
	var base: = _sample_quad(quad)
	if base.size() < 3:
		return false
	var area: = 0.0
	for i in base.size():
		var p: Vector2 = base[i]
		var q: Vector2 = base[(i + 1) % base.size()]
		area += p.x * q.y - q.x * p.y
	if area < 0.0:
		base.reverse()
	var ctr: = Vector2.ZERO
	for p in base:
		ctr += p
	ctr /= float(base.size())
	var half: = 0.0
	for p in base:
		half = maxf(half, absf((p - ctr).dot(lateral)))
	if half < 0.001:
		return false
	var rings: = []
	var specs: = [
		[TOP_Y - 0.0002, (half + LAT_PAD) / half, (EXT + RIM) / EXT], 
		[TOP_Y, 1.0, 1.0], 
	]
	for s in specs:
		var y: float = s[0]
		var ka: float = s[1]
		var kb: float = s[2]
		var ring: = PackedInt32Array()
		for p in base:
			var o: Vector2 = p - ctr
			var q: Vector2 = ctr + lateral * (o.dot(lateral) * ka) + dn * (o.dot(dn) * kb)
			ring.append(verts.size())
			verts.append(Vector3(q.x, y, q.y))
		rings.append(ring)
	# 袋喉
	var ang: = []
	for p in base:
		ang.append(atan2((p - ctr).dot(dn), (p - ctr).dot(lateral)))
	var rk: = half / 0.0480
	for k in THROAT.size():
		var y: float = THROAT[k][0]
		var blend: float = THROAT[k][1]
		var back: float = THROAT[k][2]
		var radius: float = RADII[k] * rk
		var ec: = ctr + dn * back
		var ring: = PackedInt32Array()
		for i in base.size():
			var e: = ec + lateral * cos(ang[i]) * radius + dn * sin(ang[i]) * radius
			var p: Vector2 = base[i].lerp(e, blend)
			ring.append(verts.size())
			verts.append(Vector3(p.x, y, p.y))
		rings.append(ring)
	for k in rings.size() - 1:
		var r0: PackedInt32Array = rings[k]
		var r1: PackedInt32Array = rings[k + 1]
		var m: int = r0.size()
		for i in m:
			var j: = (i + 1) % m
			idx.append_array([r0[i], r1[j], r0[j], r0[i], r1[i], r1[j]])
	# 底盖
	var last: PackedInt32Array = rings[rings.size() - 1]
	var yl: float = THROAT[THROAT.size() - 1][0]
	var center: = Vector3.ZERO
	for vi in last:
		center += verts[vi]
	center /= float(last.size())
	center.y = yl
	var cv: = verts.size()
	verts.append(center)
	for i in last.size():
		var j: = (i + 1) % last.size()
		idx.append_array([cv, last[j], last[i]])
	# 袋背皮革立板：把口部后方木框内立面整段遮住（真实球台的袋口衬皮一直做到木框顶）
	var w1: Vector2 = quad[1] + dn * RIM - lateral * PLATE_PAD
	var w2: Vector2 = quad[2] + dn * RIM + lateral * PLATE_PAD
	var y0: float = TOP_Y - 0.0010
	var y1: float = RAIL_TOP
	var iw1: = verts.size()
	verts.append(Vector3(w1.x, y0, w1.y))
	var iw2: = verts.size()
	verts.append(Vector3(w2.x, y0, w2.y))
	var iw3: = verts.size()
	verts.append(Vector3(w2.x, y1, w2.y))
	var iw4: = verts.size()
	verts.append(Vector3(w1.x, y1, w1.y))
	var nw: = (verts[iw2] - verts[iw1]).cross(verts[iw3] - verts[iw1])
	if nw.dot(Vector3(dn.x, 0.0, dn.y)) > 0.0:
		idx.append_array([iw1, iw3, iw2, iw1, iw4, iw3])
	else:
		idx.append_array([iw1, iw2, iw3, iw1, iw3, iw4])
	return true
