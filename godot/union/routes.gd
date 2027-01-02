extends RefCounted
## Atlas edge ids are stable across saves.

static func hours(atlas:Dictionary, edge_id:int, season:int)->float:
	if (season == 0 and edge_id in [9,23]) or (season == 3 and edge_id == 26):
		return -1.0
	var e:Dictionary = atlas.edges[edge_id]
	var extra := (season == 3 and bool(e.trail)) or (season == 1 and edge_id in [4,15,16])
	return float(e.h) + (2.0 if extra else 0.0)

static func point(atlas:Dictionary, edge:int, fraction:float)->Vector2:
	var line:PackedVector2Array = atlas.edges[edge].path
	var left := float(atlas.edges[edge].length) * clampf(fraction,0,1)
	for i in range(1,line.size()):
		var d := line[i].distance_to(line[i-1])
		if left <= d and d>0:
			return line[i-1].lerp(line[i],left/d)
		left -= d
	return line[-1]

static func load_atlas()->Dictionary:
	var atlas:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://union/atlas.json"))
	for edge in atlas.edges:
		var line := PackedVector2Array()
		var length := 0.0
		for p in edge.points:
			var v := Vector2(p[0],p[1])
			if line.size(): length += v.distance_to(line[-1])
			line.append(v)
		edge.path = line
		edge.length = length
		edge.a = int(edge.a)
		edge.b = int(edge.b)
	return atlas
