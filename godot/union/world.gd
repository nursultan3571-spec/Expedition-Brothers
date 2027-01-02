extends Node2D
## «Союз народов». Рисует состояние пути в координатах атласа 0.4.
## Правила видимости фишек, их движения и взаимодействия определяет сессия.

const Routes = preload("res://union/routes.gd")
const BASE := "res://art/"
const MAJOR := [0, 10]
const ART := [
	"hall", "bridge", "lodge", "well", "ruin", "gate", "tower", "boat",
	"ruin", "tower", "guild", "ruin", "hall", "stone1", "bridge", "lodge",
	"gate", "mill", "tower", "well"
]
const LAND := """
shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/ink.gdshaderinc"
uniform sampler2D wash: filter_linear_mipmap,repeat_enable;
uniform sampler2D brush: filter_linear_mipmap,repeat_enable;
uniform int season=2;
uniform vec2 origin;
uniform vec2 extent;
void fragment(){
	vec2 p = origin + UV * extent;
	vec3 raw = texture(wash,p*vec2(.0028,.0017)).rgb;
	vec3 tile = texture(brush,p*.005).rgb;
	float h = fb(.018*p);
	float grain = tile.b - .5;
	float liquid = dot(raw,vec3(.28,.58,.14));
	float dry=smoothstep(295.,55.,p.x+(h-.5)*135.+max(0.,p.y-470.)*.54);
	float lush=smoothstep(730.,990.,p.x+(h-.5)*180.);
	vec3 low = vec3(.35,.48,.26);
	vec3 high=vec3(.85,.81,.49);
	if(season==0){low=vec3(.33,.52,.32); high=vec3(.77,.82,.48);}
	if(season==1){low=vec3(.37,.53,.26); high=vec3(.89,.81,.41);}
	if(season==3){low=vec3(.52,.63,.61); high=vec3(.97,.94,.83);}
	vec3 dirt=mix(low,high,clamp(.63+.91*(h-.5)+(liquid-.68)*1.9-.19*lush,.03,1.));
	dirt=mix(dirt,mix(vec3(.72,.48,.29),vec3(1.,.88,.63),h),dry);
	dirt*=.98+grain*.12+(vn(p*.42)-.5)*.07;
	dirt=mix(dirt,vec3(.26,.21,.13),.58*tile.r*smoothstep(.42,.57,h)+.3*tile.g*dry);
	COLOR=vec4(dirt*COLOR.rgb,1.);
}
"""
const SKY := """
shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/ink.gdshaderinc"
uniform vec2 origin;
uniform vec2 extent;
uniform vec3 haze;
uniform float elapsed;
uniform float cloud;
void fragment(){
	vec2 p=origin+UV*extent;
	float v=fb(p*.012+vec2(elapsed*.034,-elapsed*.009));
	float shade=smoothstep(.51,.72,v);
	float radial=length((UV-.5)*vec2(1.,.85));
	float rim=smoothstep(.33,.73,radial);
	float mist=smoothstep(.69,1.,1.-UV.y)*.35;
	float w=mix(.105,.21,cloud)*shade+.44*rim+.064*cloud;
	COLOR=vec4(mix(vec3(.06,.12,.18),haze,mist/max(w+mist,.0001)),w+mist);
}
"""

var _atlas: Dictionary
var _props: Dictionary
var _tiles: Dictionary
var _icons: Texture2D
var _soft: Texture2D
var _title: Font = preload("res://art/fonts/Kurale-Regular.ttf")
var _face: Font = preload("res://art/fonts/PT_Serif-Web-Regular.ttf")
var _light := Daylight.new()
var _terrain := Node2D.new()
var _land := ColorRect.new()
var _air := ColorRect.new()
var _saved_season := -1
var _focus := Vector2.ZERO
var _scale := Vector2.ONE
var _extent := Vector2.ZERO
var _state: Dictionary
var _elapsed := 0.0
var _positions := PackedVector2Array()
var _river := PackedVector2Array()
var _brook := PackedVector2Array()
var _paths: Array[PackedVector2Array] = []
var _closed: Array[int] = []
var _spots: Array[Dictionary] = []
var _rows: Array[Node2D] = []
var _random := RandomNumberGenerator.new()
var _lamps := PackedVector2Array()

func _ready() -> void:
	_atlas = Routes.load_atlas()
	_props = JSON.parse_string(FileAccess.get_file_as_string("res://data/regions/chapter_one_art.json")).atlas.rects
	_icons = load(BASE+"chapter_one/map/atlas.webp")
	_soft = _glow()
	_setup_filter(_land, LAND, -3)
	_land.material.set_shader_parameter("wash",load(BASE+"chapter_one/map/land.webp"))
	_land.material.set_shader_parameter("brush",load(BASE+"chapter_one/map/tile.webp"))
	_setup_filter(_air, SKY, -1)
	_terrain.z_index = -2
	_terrain.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_terrain)
	for data: Dictionary in _atlas.nodes:
		_positions.push_back(Vector2(data.x,data.y))
	_river = _vecs(_atlas.river)
	# На схеме 0.4 восточный берег перекрывает тракт к Белому мосту.
	# Отводим живописную кромку у брода, сохраняя место перехода.
	for j in _river.size():
		var y := _river[j].y
		_river[j].x += smoothstep(594,621,y)*(1.0-smoothstep(631,684,y))*21.0
	_brook = _vecs(_atlas.brook)
	for edge: Dictionary in _atlas.edges:
		_paths.append(edge.path)
	_random.seed = 740231
	_generate()
	_terrain.draw.connect(_paint_floor)
	for i in 12:
		var row := Node2D.new()
		_terrain.add_child(row)
		row.draw.connect(_paint_row.bind(row,i))
		_rows.append(row)


func _setup_filter(rect: ColorRect, code: String, z: int) -> void:
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = z
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	add_child(rect)


func _glow() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0,.24,.6,1])
	g.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.74),Color(1,1,1,.22),Color(1,1,1,0)])
	var halo := GradientTexture2D.new()
	halo.gradient = g
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.5,.5)
	halo.fill_to = Vector2(.5,0)
	return halo


func _vecs(array: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for v: Array in array:
		pts.push_back(Vector2(v[0],v[1]))
	return pts


func world_to_screen(p: Vector2) -> Vector2:
	return (p-_focus)*_scale + _extent * Vector2(.5,.54)


func show_world(state: Dictionary) -> void:
	_state = state
	if not is_node_ready():
		return
	_extent = get_viewport_rect().size
	_focus = state.position
	var factor := maxf(_extent.x/307.0,_extent.y/215.0) * float(state.zoom)
	_scale = Vector2(factor,factor*.91)
	_terrain.scale = _scale
	_terrain.position = world_to_screen(Vector2.ZERO)
	var dt := minf(.08,get_process_delta_time())
	if state.get("moving", false):
		_elapsed += dt
	_light.set_hour(fposmod(float(state.time),24))
	var t := _light.tint
	_terrain.modulate = Color(t.x,t.y,t.z)
	_land.modulate = _terrain.modulate
	for filter: ColorRect in [_air,_land]:
		filter.size = _extent
		filter.material.set_shader_parameter("origin",-_terrain.position/_scale)
		filter.material.set_shader_parameter("extent",_extent/_scale)
	_air.material.set_shader_parameter("elapsed",_elapsed)
	_air.material.set_shader_parameter("haze",_light.haze)
	_air.material.set_shader_parameter("cloud",0.0 if state.weather=="clear" else 1.0)
	if _saved_season != int(state.season):
		_saved_season = int(state.season)
		_land.material.set_shader_parameter("season",_saved_season)
		_closed = []
		for index in _paths.size():
			if Routes.hours(_atlas,index,_saved_season)<0:
				_closed.append(index)
		_terrain.queue_redraw()
		for row in _rows:
			row.queue_redraw()
	queue_redraw()


func _map_piece(p: Vector2, key: String, width: float, tint := Color.WHITE) -> void:
	if not _props.has(key) and not _tiles.has(key):
		var dir := "chapter_one" if key in ["d1","d2","p1","ms1"] else "region_01"
		_tiles[key] = load(BASE+dir+"/map/"+key+".webp")
	_spots.append({"p":p,"key":key,"w":width,"tint":tint})


func _point_free(occupancy: Image, pos: Vector2, radius: float) -> bool:
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2.ZERO]:
		var xy := Vector2i(pos+d*radius)
		if xy.x<0 or xy.y<0 or xy.x>=1100 or xy.y>=860:
			return false
		if occupancy.get_pixelv(xy).r>.1:
			return false
	return true


func _reserve(occ: Image, path: PackedVector2Array, margin: int) -> void:
	for j in range(path.size()-1):
		var n := ceili(path[j].distance_to(path[j+1])/margin)
		for k in n:
			var start := Vector2i(path[j].lerp(path[j+1],float(k)/n))
			occ.fill_rect(Rect2i(start-Vector2i.ONE*margin,Vector2i.ONE*margin*2),Color.WHITE)


func _generate() -> void:
	var rng := _random
	var occ := Image.create_empty(1100,860,false,Image.FORMAT_L8)
	for path in _paths:
		_reserve(occ,path,5)
	for p in _positions:
		occ.fill_rect(Rect2i(Vector2i(p)-Vector2i(25,27),Vector2i(50,38)),Color.WHITE)
	_reserve(occ,_river,10)
	_reserve(occ,_brook,6)
	# Поля, склоны, тростник и перелески окружают дорогу, не заслоняя развилок.
	for i in 670:
		var p := Vector2(rng.randf_range(0,1080),rng.randf_range(0,830))
		var w := rng.randf_range(19,84)
		if not _point_free(occ,p-Vector2(0,w*.17),w*.41):
			continue
		var keys := ["h1","h2","h1","p1"]
		if p.x<240 and p.y<480:
			keys.assign(["d1","d2","ms1"])
		elif p.x>780 or p.y<180:
			keys.assign(["f1","f2","f3"])
		_map_piece(p,keys[rng.randi()%keys.size()],w,Color(1,1,1,.54))
	for cluster in [[78,352],[230,300],[324,78],[480,22],[720,32],[902,342],[1036,566],[855,729],[112,711]]:
		for i in 18:
			var p := Vector2(cluster[0]+rng.randf_range(-76,76),cluster[1]+rng.randf_range(-95,95))
			var w := rng.randf_range(34,98)
			if _point_free(occ,p-Vector2(0,w*.24),w*.27):
				_map_piece(p,["ms1","ms1","d2"][i%3] if p.x<260 else ["mR","mL","pk","bL","bR"][i%5],w)
	for i in 650:
		var center := Vector2(rng.randf_range(0,1080),rng.randf_range(0,835))
		if center.x < 255 and center.y<480 and rng.randf()<.84:
			continue
		var forest := center.x>808 and center.y<270
		var count := rng.randi_range(3,13) if not forest else 45
		var radius := rng.randf_range(8,39)
		for j in count:
			var p := center+Vector2(rng.randfn(),rng.randfn()*.62)*radius*.6
			var size := rng.randf_range(5,13)
			if not _point_free(occ,p-Vector2(0,5),size*.41):
				continue
			var key := "t%d" % (rng.randi()%4 if forest else rng.randi()%8)
			if j%8==0:
				key = "s%d" % (int(i%2))
			_map_piece(p,key,size,Color(1,1,1,rng.randf_range(.8,1)))
	for water in [_river,_brook]:
		for i in 290:
			var p: Vector2 = water[rng.randi()%water.size()]
			p.x += (10 if water==_river else 6)*(-1 if i%2 else 1)
			if _point_free(occ,p,0):
				_map_piece(p,"reed",rng.randf_range(2,7))
	for i in 860:
		var p := Vector2(rng.randf_range(0,1050),rng.randf_range(0,830))
		if _point_free(occ,p,3):
			_map_piece(p,["s0","s1","stone0","s0","s1"][i%5],rng.randf_range(3,8))
	for i in _positions.size():
		_settlement(i,_positions[i])
	_spots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.p.y<b.p.y)


func _settlement(i: int,p: Vector2) -> void:
	var rng := _random
	if i in MAJOR:
		for j in 24:
			var a := TAU*j/24.0
			var off := Vector2(cos(a)*33,sin(a)*14)
			off += Vector2(rng.randfn(),rng.randfn())*3.7
			_map_piece(p+off,"house%d" % (j%3),rng.randf_range(10,18))
			if j%3==0:
				_lamps.append(p+off-Vector2(0,3))
		_map_piece(p+Vector2(-24,1),"tower",19)
		_map_piece(p+Vector2(22,4),"tower" if i==0 else "mill",21)
		_map_piece(p+Vector2(0,12),"gate",18)
		_map_piece(p+Vector2(7,-9),"guild" if i==0 else "hall",25)
		_map_piece(p+Vector2(-4,2),ART[i],34)
	elif i in [1,14]:
		_map_piece(p,"bridge",20)
		_map_piece(p+Vector2(-20,8),"fair1" if i==1 else "tower",14)
		_map_piece(p+Vector2(20,10),"fair0" if i==1 else "t1",15)
	elif i==8:
		_map_piece(p,"ruin",22)
		_map_piece(p+Vector2(-12,5),"boat",13)
	else:
		for j in 8:
			var a := TAU*j/8.0
			var off := Vector2(20*cos(a),9*sin(a))
			var kind := "t%d" % (j%8)
			if i in [3,6,4,13,18,7]:
				kind = ["tent1","b2","stone0","stone1","s0","tent0","stone0","dead"][j]
			elif j%3==0:
				kind = "house%d" % (j/3)
			_map_piece(p+off,kind,rng.randf_range(7,14))
		_map_piece(p,ART[i],24)
	if i not in [4,8,11,13]:
		_lamps.append(p-Vector2(0,5))


func _paint_row(row: Node2D, i: int) -> void:
	for s: Dictionary in _spots:
		var p: Vector2 = s.p
		if clampi(floori(p.y/80),0,11)!=i:
			continue
		var k: String = s.key
		var w: float = s.w
		var c: Color = s.tint
		if not _props.has(k):
			var tex: Texture2D = _tiles[k]
			var h := float(tex.get_height())/tex.get_width()*w
			row.draw_texture_rect(tex,Rect2(p-Vector2(w*.5,h*.97),Vector2(w,h)),false,c)
			continue
		var r: Array = _props[k]
		var h: float = w*r[3]/r[2]
		if k.begins_with("t") and k.length()==2:
			if _saved_season==2 and k in ["t4","t6"]:
				c *= Color(1.31,.88,.63)
			if _saved_season==3 and k in ["t4","t5","t6","t7"]:
				r = _props["b%d" % (int(p.x)%3)]
		var shadow := Vector2(w*1.68,h*.34)
		row.draw_texture_rect(_soft,Rect2(p-shadow*Vector2(.68,.64),shadow),false,Color(.16,.17,.08,.44))
		var offset := .5 if k=="bridge" else .96
		row.draw_texture_rect_region(_icons,Rect2(p-Vector2(w*.5,h*offset),Vector2(w,h)),Rect2(r[0],r[1],r[2],r[3]),c)


func _paint_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 472031
	var fields := ["#c88848a0","#efc35bad","#dfaf6399","#86843e9c","#98673680"]
	if _saved_season==3:
		fields = ["#96846a42","#bec3b657"]
	for field in [[359,721],[567,648],[724,583],[699,496],[473,548],[269,562],[833,536],[401,648]]:
		var corner := Vector2(field[0],field[1])
		var tilt := rng.randf_range(-.46,.33)
		for i in range(-2,3):
			for j in range(-2,3):
				if rng.randf()<.16 or (abs(i)+abs(j)>3 and rng.randf()<.5):
					continue
				var pos := corner + Vector2(i*19,j*10).rotated(tilt)
				_terrain.draw_set_transform(pos,tilt)
				var fill := Color(fields[rng.randi()%fields.size()])
				_terrain.draw_rect(Rect2(0,0,18.6,9.5),fill)
				for t in range(1,8):
					_terrain.draw_line(Vector2(0,t*1.2),Vector2(18,t*1.2),Color(.25,.17,.05,.22),.24,true)
	_terrain.draw_set_transform(Vector2.ZERO)
	var high_water := 1.25 if _saved_season==0 else 1.
	for water in [_river,_brook]:
		var w := (15.0 if water==_river else 7.5)*high_water
		for layer in [[2.1,"#4e693a29"],[1.6,"#555f3744"],[1.32,"#a38a52"],[1.23,"#efca8f"],[1.10,"#4c5c47"],[1.06,"#acd0ad"],[.92,"#60a297"],[.75,"#43858b"],[.5,"#317586"]]:
			_terrain.draw_polyline(water,Color(layer[1]),w*layer[0],true)
		for j in range(1,water.size()):
			var point: Vector2 = water[j]
			var u: Vector2 = point.direction_to(water[j-1])
			for t in 3:
				var a: Vector2 = point+u.orthogonal()*rng.randf_range(-.48,.48)*w
				_terrain.draw_line(a,a+u*rng.randf_range(1,6),Color(.96,1,.91,rng.randf_range(.1,.5)),.27,true)
	for i in _paths.size():
		var path := _paths[i]
		if i in _closed:
			for seg in range(1,path.size(),2):
				_terrain.draw_line(path[seg-1],path[seg],Color("#66553888"),1.0,true)
			continue
		var w := 1.6 if _atlas.edges[i].trail else 4.1
		for layer in [[1.85,"#865d3539"],[1.23,"#6f56398f"],[1.04,"#bd9359"],[.85,"#f7d89a"]]:
			_terrain.draw_polyline(path,Color(layer[1]),w*layer[0],true)
		if _atlas.edges[i].trail:
			continue
		for j in range(1,path.size()):
			var a := path[j-1]
			var b := path[j]
			var n := a.direction_to(b).orthogonal()
			for d in [-.73,.73]:
				_terrain.draw_line(a+n*d,b+n*d,Color("#95633288"),.31,true)
			for t in 4:
				var point := a.lerp(b,rng.randf())+n*rng.randf_range(-2.1,2.1)
				_terrain.draw_circle(point,rng.randf_range(.06,.21),Color("#6c48377a"))
	# Малые мосты на пересечении притоков и сухопутных путей.
	for path in _paths:
		for j in range(1,path.size()):
			for water in [_river,_brook]:
				for k in range(1,water.size()):
					var p: Variant = Geometry2D.segment_intersects_segment(path[j-1],path[j],water[k-1],water[k])
					if p == null or p.distance_to(_positions[1])<14 or p.distance_to(_positions[14])<14:
						continue
					var angle := (path[j]-path[j-1]).angle()
					var length := 12 if water==_river else 7
					_terrain.draw_set_transform(p,angle)
					_terrain.draw_rect(Rect2(-length,-3,length*2,6),Color("#72503a"))
					for board in range(-length,length):
						_terrain.draw_rect(Rect2(board,-2,.85,4),Color("#edc888"))
					_terrain.draw_set_transform(Vector2.ZERO)


func _glare(p: Vector2, size: Vector2,c: Color) -> void:
	draw_texture_rect(_soft,Rect2(p-size*.5,size),false,c)


func _draw() -> void:
	if _state.is_empty() or _extent==Vector2.ZERO:
		return
	var visible_rect := Rect2(Vector2.ZERO,_extent).grow(100)
	for p in _lamps:
		if _light.night>.01 and visible_rect.has_point(world_to_screen(p)):
			_glare(world_to_screen(p),Vector2(86,69),Color(1,.54,.18,.5*_light.night))
			_glare(world_to_screen(p),Vector2(22,18),Color(1,.91,.46,_light.night))
	for i in _positions.size():
		var location := _positions[i]
		var pos := world_to_screen(location)
		if not visible_rect.has_point(pos):
			continue
		if i in _state.known or location.distance_to(_focus)<69:
			var dy := 39 if i in MAJOR else 27
			_caption(_atlas.nodes[i].name,pos-Vector2(0,dy*_scale.y), i in MAJOR)
	var k := clampf(_scale.x/4.5,.73,1.42)*float(_state.get("size",1.0))
	var center := world_to_screen(_focus)
	for actor: Dictionary in _state.actors:
		var pos := world_to_screen(actor.pos)
		if not visible_rect.has_point(pos):
			continue
		if actor.kind=="caravan" and actor.label=="":
			pos = center+Vector2(70*k,3)
		elif pos.distance_to(center)<40*k:
			pos.y -= 44*k
		_actor(actor,pos,k)
	var size := Vector2(108,57)*k
	_glare(center,size*2,Color(1,.82,.4,.16+.44*_light.night))
	draw_set_transform(center,0,Vector2(1,.35))
	draw_circle(Vector2.ZERO,30*k,Color("#193a39b9"))
	draw_circle(Vector2.ZERO,29*k,Color("#fff2be"),false,2.9,true)
	draw_circle(Vector2.ZERO,32*k,Color("#634322"),false,1.6,true)
	draw_set_transform(Vector2.ZERO)
	var dir := -1.0 if float(_state.direction)<0 else 1.0
	var party := clampi(int(_state.party),1,7)
	for j in range(party-1,-1,-1):
		var p := center+Vector2((party-1)*6-j*12,2*(j%2))*Vector2(dir,1)*k
		var step := int(_elapsed*10+j*2)%8 if _state.moving else 8
		var sprite: String = ["looks/scout_hm","looks/guard_hf_spear","looks/bers_hm_sword"][int(_state.get("hero",0))%3] if j==0 else ["looks/scout_hf","looks/guard_hm_sword"][j%2]
		_piece(p,sprite,step,63*k,dir,true)
	var point := center-Vector2(0,63*k)
	var diamond := PackedVector2Array([point+Vector2(0,7),point+Vector2(-5,0),point-Vector2(0,8),point+Vector2(5,0),point+Vector2(0,7)])
	draw_colored_polygon(diamond,Color("#ffde84"))
	draw_polyline(diamond,Color("#6d5128"),1.3,true)
	_weather()


func _caption(label: String,p: Vector2,big: bool=false) -> void:
	var font_size := 26 if big else 19
	var w := _title.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var origin := (p - Vector2(w*.5,0)).round()
	_glare(p-Vector2(0,7),Vector2(w*1.9+50,53),Color("#1e281d82"))
	_glare(p-Vector2(0,7),Vector2(w*1.6+50,49),Color("#1a241dc7"))
	draw_string_outline(_title,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,Color("#202c27"))
	draw_string(_title,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("#ffecbd"))


func _piece(p: Vector2,path: String,frame: int,w: float,dir: float,human := false) -> void:
	if not _tiles.has(path):
		_tiles[path] = load(BASE+path+".webp")
	var src := LookSheet.hero_cell(frame) if human else LookSheet.foe_cell(frame)
	_glare(p,Vector2(w*.83,w*.21),Color("#332314bb"))
	draw_set_transform(p,0,Vector2(dir,1))
	draw_texture_rect_region(_tiles[path],Rect2(-w*.5,-w*.94,w,w),src)
	draw_set_transform(Vector2.ZERO)


func _actor(actor: Dictionary,p: Vector2,k: float) -> void:
	var frame := int(_elapsed*4)%8
	match actor.kind:
		"caravan","battle":
			_piece(p+Vector2(-21,2)*k,"folk/horse",frame,59*k,1)
			_glare(p+Vector2(12,0)*k,Vector2(54,15)*k,Color("#392913ba"))
			draw_texture_rect_region(_icons,Rect2(p-Vector2(13,35)*k,Vector2(54,37)*k),Rect2(6,702,190,130))
			if actor.kind=="battle":
				_piece(p-Vector2(39,-7)*k,"foes/wolf",8+frame%4,66*k,-1)
				_glare(p,Vector2(94,76)*k,Color(1,.23,.02,.42))
		"bandit":
			_piece(p,"foes/thug",frame,66*k,1)
		"beast":
			_piece(p,"foes/wolf",frame,77*k,1)
		"patrol","company":
			_piece(p-Vector2(13,3)*k,"looks/guard_hm_sword",int(_elapsed*9)%8,53*k,1,true)
			_piece(p,"looks/scout_hf",int(_elapsed*9+2)%8,53*k,1,true)
		"track":
			if actor.label=="Брошенный груз":
				draw_texture_rect_region(_icons,Rect2(p-Vector2(19,18)*k,Vector2(38,23)*k),Rect2(686,844,150,80))
			else:
				for i in 8:
					var step := p+Vector2(i*2+(i%2)*6,i*6)*k
					draw_circle(step,4.0*k,Color("#fff2bbaa"))
					draw_circle(step,2.5*k,Color("#603b21"))
		"lair":
			draw_texture_rect(_tiles["f2"],Rect2(p-Vector2(55,55)*k,Vector2(110,55)*k),false,Color(.72,.68,.65))
			draw_arc(p+Vector2(0,-7)*k,11*k,PI,TAU,27,Color("#3f3025"),13*k,true)
			draw_circle(p-Vector2(0,8)*k,9*k,Color("#291d17"))
		"deer":
			_doe(p,k)
			_doe(p+Vector2(-25,3)*k,k*.73)
		_:
			draw_circle(p,6,Color("#ab5e32"))
	if not actor.get("label","").is_empty():
		var msg: String = actor.label
		var size := _face.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
		var origin := (p+Vector2(-size.x*.5,23)).round()
		var colour := Color("#ffb995") if actor.kind in ["bandit","battle","beast","lair"] else Color("#ffedbf")
		draw_string_outline(_face,origin,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,Color("#272216"))
		draw_string(_face,origin,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,15,colour)


func _weather() -> void:
	if _state.weather=="clear":
		return
	var snow: bool = _state.weather=="snow"
	for i in 180:
		var a := sin(i*5423.0)*8314.0
		var b := cos(i*4371.0)*3851.0
		var speed := 1.0+sin(i)*.35
		var p := Vector2(fposmod(a-_elapsed*(14.0 if snow else 70.0)*speed,_extent.x),fposmod(b+_elapsed*(55.0 if snow else 440.0)*speed,_extent.y))
		if snow:
			draw_circle(p,1.5*speed,Color(1,1,1,.76))
		else:
			draw_line(p,p+Vector2(-2,12)*speed,Color(.88,.96,1,.42),1,true)

func _doe(p: Vector2,k: float) -> void:
	_glare(p,Vector2(44,10)*k,Color("#39291399"))
	var coat := Color("#90532f")
	var dark := Color("#503125")
	draw_set_transform(p,0,Vector2.ONE*k)
	for j in [-7,-4,4,7]:
		var dx := sin(j+_elapsed*8)*3.0
		draw_line(Vector2(j,-14),Vector2(j+dx,0),dark,1.6,true)
	draw_line(Vector2(-8,-13),Vector2(5,-13),dark,10,true)
	draw_line(Vector2(-8,-14),Vector2(5,-14),coat,8,true)
	draw_line(Vector2(-8,-13),Vector2(-11,-17),Color("#ffecc5"),3.2,true)
	draw_line(Vector2(5,-12),Vector2(10,-24),coat,5,true)
	draw_line(Vector2(9,-23),Vector2(15,-21),dark,4,true)
	draw_line(Vector2(8,-24),Vector2(5,-29),coat,2.7,true)
	draw_set_transform(Vector2.ZERO)
