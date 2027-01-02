extends Node2D
## Один набор акварельных планов для дороги, привала и приближения к поселению.
## s.progress ведёт камеру от вида сверху на землю к взгляду из-за плеча.
## Здесь нет часов мира, перемещения по ребру и правил столкновения.

const VISTA := "region_01/vista/"
const SCENE := "scenery/"
const PEOPLE := ["blade_hm", "scout_hf", "guard_hm_spear", "priest_ef", "archer_hf", "blade_em", "druid_nf"]
const CITIES := ["Вельмар", "Орена", "Эларин", "Тар-Вель", "Сухая гавань"]
const WEST := ["Разлом Кадара", "Сухая гавань", "Тар-Вель", "Колодцы Зара", "Сад на солончаках"]
var _cache := {}
var _state := {}
var _t := 0.0
var _distance := 0.0
var _light := Color.WHITE
var _night := 0.0
var _glow: GradientTexture2D
var _sky := GradientTexture2D.new()
var _base := 440.0
var _highland := false
var _focus := 820.0
var _winter := false
var _where := ""
var _west := false
var _cast := 1
var _dusk := 0.0
var _dawn := 0.0
var _tree := "oak0"

func _ready() -> void:
	_glow = GradientTexture2D.new()
	_glow.width = 256
	_glow.height = 256
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1, 0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0, .15, .55, 1])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE * Color(1, 1, 1, .72), Color(1, 1, 1, .18), Color(1, 1, 1, 0)])
	_sky.width = 2
	_sky.height = 512
	_sky.fill_to = Vector2(0, 1)
	_sky.gradient = Gradient.new()
	_sky.gradient.offsets = PackedFloat32Array([0, .6, 1])
	_sky.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])

func present(s: Dictionary) -> void:
	_state = s
	_where = s.name
	_cast = clampi(int(s.party), 1, 7)
	_west = _where in WEST
	_highland = _where in ["Орена", "Каменные арки", "Холм Ветров", "Плотина"]
	_winter = s.season == 3
	_tree = "deadtree" if _winter or _west else ("oak1" if s.season == 2 else "oak0")
	var dt := get_process_delta_time() if not s.get("paused", false) else 0.0
	_t += dt
	if _where == "Плотина" and s.time >= 5 and s.time <= 8:
		_dawn += dt
	else:
		_dawn = 0.0
	if s.moving and s.mode == "side":
		_distance += dt * 110.0 * float(s.get("direction", 1))
	_night = 1.0 - smoothstep(4.25, 7.8, minf(s.time, 25.0 - s.time))
	_dusk = 1.0 - smoothstep(0, 2.75, minf(absf(s.time - 6.75), absf(s.time - 18.25)))
	if s.mode == "camp":
		_night = maxf(_night, .44)
	_light = Color.WHITE.lerp(Color("ffc07b"), _dusk * .75).lerp(Color("566790"), _night)
	if s.weather != "clear":
		_light = _light * Color("ced8de")
	queue_redraw()

func _tex(id: String) -> Texture2D:
	if not _cache.has(id):
		_cache[id] = load("res://art/%s.webp" % id)
	return _cache[id]

func _img(id: String, x: float, y: float, w: float, h: float, tint := Color.WHITE, flip := false) -> void:
	draw_texture_rect(_tex(id), Rect2(x + (w if flip else 0.0), y, -w if flip else w, h), false, tint)

func _bloom(p: Vector2, radius: float, tint: Color) -> void:
	draw_texture_rect(_glow, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)

func _draw() -> void:
	if _state.is_empty():
		return
	var size := get_viewport_rect().size
	# 1280×720 layout, adjust vertical crop when the camera is wider or taller.
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1280, 720))
	var approach: bool = _state.mode in ["arrival", "town"]
	var p := clampf(float(_state.progress), 0, 1) if _state.mode == "arrival" else 1.0
	var tilt := smoothstep(.05, .8, p)
	var zoom := smoothstep(.25, 1, p)
	_base = lerpf(-95, 449, tilt) if approach else 456.0
	_focus = lerpf(680, 866, tilt) if approach else 640.0
	_skyline(zoom if approach else 0.0)
	if approach:
		_town(zoom, tilt)
	else:
		_profile(_state.mode)
	if _where == "Плотина" and _state.mode in ["side", "town", "arrival"]:
		_millpond()
	_atmosphere()
	if _state.mode == "arrival":
		var bars := 37 * smoothstep(0, .15, p) * (1.0 - smoothstep(.87, 1, p))
		draw_rect(Rect2(0,0,1280,bars), Color("13141b"))
		draw_rect(Rect2(0,720-bars,1280,bars), Color("13141b"))

func _skyline(zoom: float) -> void:
	var overcast: bool = _state.weather != "clear"
	var colors := PackedColorArray([
		Color("779397" if overcast else "3783a3").lerp(Color("616a97"), _dusk).lerp(Color("101b39"), _night),
		Color("c3cdd0" if overcast else "addce0").lerp(Color("ffa569"), _dusk).lerp(Color("34456a"), _night),
		Color("dedcca" if overcast else "fff0c5").lerp(Color("ffe19a"), _dusk).lerp(Color("76547b"), _night)])
	if colors != _sky.gradient.colors:
		_sky.gradient.colors = colors
	draw_texture_rect(_sky,Rect2(0,0,1280,maxf(1,_base)),false)
	var sun := Vector2(506, _base - 270 + 112 * _dusk)
	if _night > .45:
		for i in 92:
			draw_circle(Vector2(fposmod(941*i,1280), _base - fposmod(i*i*73,508)),.6 + absf(sin(i)), Color(1,1,.86, _night * (.38 + .25 * sin(_t + i))))
	if not overcast:
		_bloom(sun, 262, Color(1, .9, .62, .79).lerp(Color(.64,.77,1,.29),_night))
		draw_circle(sun,34,Color("fffbe1").lerp(Color("b9d7ff"),_night))
	for i in 7:
		var x := fposmod(i*617 + _t*(2+i*.7) - _distance*.018,2000)-535
		_img(SCENE+"cloud"+str(i%2), x, _base - 469 + fposmod(i*111,197), 466,142,Color(_light,.46 if not overcast else .85))
	_img(VISTA+"vf", -250, _base-271, 1800,260, Color(_light,.72))
	if _west:
		_img("chapter_one/map/ms1",200,_base-280,770,267,Color(_light,.75))
	else:
		var shift := 163.0 if _highland else 0.0
		_img(VISTA+"vp", 354 - zoom*30 - shift, _base - 326 - zoom*24, 691+zoom*50, 283+zoom*24, Color(_light,.63))
	_img(VISTA+"vl", -262-zoom*97, _base-327, 922,345, Color(_light,.9))
	_img(VISTA+"vr", 754+zoom*88, _base-365, 738,372, Color(_light,.9))
	_bloom(Vector2(520,_base-85),430,Color(1,.91,.75,.47*(1-_night)))
	_img(VISTA+"vh", -320, _base - 148, 1920, 169, _light)
	_repeat(SCENE+("far_dunes" if _west else "far_fields"), 1430, _base-95, 137, _distance*.15, _light)
	for i in 11:
		var x := fposmod(_t*23 + i*19 + 350,1560)-115
		var y := _base - 252 + sin(_t*1.5 + i)*5 + absf(5-i)*8
		var flap := 5*sin(_t*5+i)
		draw_polyline(PackedVector2Array([Vector2(x-5,y+flap),Vector2(x,y),Vector2(x+5,y+flap)]), Color("39444a"),1.5,true)

func _repeat(id: String, w: float, y: float, h: float, offset: float, tint: Color) -> void:
	var x := -fposmod(offset, w)
	while x < 1280:
		_img(id,x,y,w+1,h,tint)
		x += w

func _town(zoom: float, tilt: float) -> void:
	var h := 1.0 + zoom*.32
	var front := _base + 12
	var settlement := _where in CITIES
	var count := 7 if settlement else 2
	if _highland:
		_terraces(front)
	if _where in ["Вельмар","Белый мост","Мост Сильвен","Плотина"]:
		_viaduct(front, h)
	var facade := 595.0 if settlement else 340.0
	# Keep the centre of the gate at the distant end of the winding road.
	var roof := Color("fcf2e1").lerp(Color("6e8eae") if _where == "Орена" else Color("ffe396"), .42)
	for i in count:
		var x := _focus + ((i%3)*116-130 + i*14)*h
		var y := front - (70 - i*6)*h
		var width := (248 + i*15)*h
		_img(VISTA+"camp", x-width*.5, y-width*.29, width, width*.34, _light*roof, i%2==1)
	if settlement:
		if _highland:
			_windmill(_focus + 122*h,front-78*h,h)
			_keep(_focus - 100*h,front-54*h,h*.61)
		else:
			_keep(_focus + 16*h,front-89*h,h*.83)
			_keep(_focus - 128*h,front-54*h,h*.64)
			_keep(_focus + 120*h,front-39*h,h*.75)
	elif _where=="Плотина":
		_windmill(_focus - 48*h,front-43*h,h*.93)
	elif _where in ["Три печи","Меловой двор","Гончарный спуск"]:
		for j in 3:
			var chimney := Vector2(_focus+(j*32-57)*h,front-(141+j*9)*h)
			draw_rect(Rect2(chimney,Vector2(18,98)*h),_light*Color("98543b"))
			draw_rect(Rect2(chimney-Vector2(2,2),Vector2(22,10)*h),_light*Color("643633"))
			for k in 8:
				var f := fposmod(_t*.23+k*.125+j*.27,1)
				_img(SCENE+"puff",chimney.x-10+56*f,chimney.y-126*f,30+f*66,43+f*36,Color(_light,(1-f)*.74))
	for i in 28:
		var away := (125 + i*29)*h * (1 if i%2 else -1)
		var hei := (25 + i%5*10)*h
		_img(SCENE+_tree,_focus + away,front-hei,hei*.80,hei,_light * Color(.91,.9,.95))
	_img(VISTA+"camp", _focus-facade*h*.52, front-facade*h*.296, facade*h, facade*h*.34, _light)
	_approach_road(front, tilt, zoom)
	for i in 10:
		var side := 1 if i%2 else -1
		var dep := (11-i)*.085
		var y := lerpf(front,750,dep*dep)
		var x := _focus - tilt*dep*292 + side*(98 + dep*840) + 34*sin(2*i)
		var hei := (77+dep*345)*h
		_img(SCENE+(_tree if i%4 else "birch0"), x-hei*.47,y-hei,hei*.92,hei, _light * Color(.9,.88,.93), side > 0)
	for i in 8:
		var f := fposmod(_t*.21 + i*.125,1)
		var p := Vector2(_focus+101*h+f*33*h, front - h*(161+f*97))
		_img(SCENE+"puff",p.x,p.y,20+f*48,23+f*28, Color(_light,(1-f)*.36))
	for i in 32:
		var a := i/32.0
		var y := front+(720-front)*a
		var bush_height := 14 + 80*a
		var x := _focus - a*319 + (1 if i%2 else -1)*(211+a*323+sin(4*i)*117)
		_img(SCENE+"bush",x-bush_height*.9,y-bush_height,bush_height*1.8,bush_height,_light*Color("b5bba1"))
	var hero_size := lerpf(73,225,tilt*.58+zoom*.42)
	var feet := lerpf(433,617,tilt)
	for i in _cast:
		var j := _cast-i-1
		var x := lerpf(640,528,tilt) + floori((j+1)*.5)*hero_size*.58*(-1 if j%2 else 1)
		_hero(j,Vector2(x,feet - j*12),hero_size*(1-j*.065),"back")
	for i in 6:
		var ext := (265 + 130*tilt) * (1 - (i%3)*.23)
		var x := (1180 if i%2 else -90) + (i%3)*(103 if i%2 else -103) + (zoom*54 if i%2 else -zoom*54)
		_img(SCENE+"bush",x-96,588 + i*11,ext,ext*.65,_light*Color("797763"))

func _keep(x: float, y: float, h: float) -> void:
	for i in 3:
		var level: int = [114,179,132][i]
		var extent := 31*h
		var p := Vector2(x + (i-1)*extent*.98,y - level*h)
		var stone := Color("f5dcb0")*_light
		var shadow := Color("a58673")*_light
		var line := Color("55464a")*_light
		draw_rect(Rect2(p,Vector2(extent,(level+5)*h)),line)
		draw_rect(Rect2(p+Vector2(1,0),Vector2(extent-2,level*h)),stone)
		draw_rect(Rect2(p+Vector2(extent*.53,0),Vector2(extent*.42,level*h)),shadow)
		var peak := p+Vector2(extent*.5,-extent*(2.0 if i==1 else 1.4))
		draw_line(peak, peak-Vector2(0,26*h),line,1.5)
		var banner := peak-Vector2(0,25*h)
		draw_colored_polygon(PackedVector2Array([banner,banner+Vector2(28*h, 2+sin(_t*4+i)*4),banner+Vector2(0,10*h)]),Color("cc5727")*_light)
		draw_colored_polygon(PackedVector2Array([peak,p-Vector2(4,0),p+Vector2(extent+4,0)]),Color("8b4636")*_light)
		draw_colored_polygon(PackedVector2Array([peak,p+Vector2(extent*.57,0),p+Vector2(extent+4,0)]),Color("403647")*_light)
		for j in 3:
			var win := p + Vector2(7,9+j*22)*h
			draw_rect(Rect2(win,Vector2(5,12)*h),line.lerp(Color("ffcc74"),_night))
			draw_line(p+Vector2(-2,5+j*22)*h,p+Vector2(33,5+j*22)*h,line,1.5)
			if _night>.3:
				_bloom(win+Vector2(3,6),16*h,Color(1,.65,.23,_night*.45))

func _approach_road(front: float, tilt: float, zoom: float) -> void:
	# Depth slices sample a narrow strip up close and much wider ground at the gate.
	var atlas := _tex(VISTA+"near")
	var ground := _light * (Color("ecdec8") if not _winter else Color(1.3,1.3,1.55))
	for i in 48:
		var vertices := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner in [0,1,2,3]:
			var t := (i + (1 if corner>=2 else 0))/48.0
			var left: bool = corner==0 or corner==3
			var end_x := _focus + t*(603-_focus)*tilt
			var extent := 1640 + tilt*t*(1550+zoom*640)
			var v := lerpf(.006,.95 - zoom*.12,t / maxf(.1,1+(1-t)*tilt*.95))
			var u := .58 - smoothstep(.35,.67,v)*.13 + (.5 if not left else -.5)*1284/extent + (640-end_x)/extent
			vertices.append(Vector2(-2 if left else 1282,lerpf(front,722,t)))
			uv.append(Vector2(u,v))
		draw_polygon(vertices,PackedColorArray([ground]),uv,atlas)

func _profile(mode: String) -> void:
	var side := mode=="side"
	var scroll := _distance if side else 0.0
	var path := "land_dry" if _west else ("land_pale" if _winter else "land_grass")
	_repeat(SCENE+("far_pines" if _winter else "far_birches"), 1450, 327, 187,scroll*.45,Color(_light,.89))
	_repeat(SCENE+path,1390,420,319,scroll,_light)
	for i in 8:
		var x := fposmod(i*421-scroll,1800)-240
		var ht := 105.0 + (i%4)*54
		_img(SCENE+(_tree if i%3 else "birch0"),x,476-ht,ht*.72,ht, _light, i%3==1)
	if mode=="camp":
		_camp()
	elif mode=="battle":
		_battle()
	else:
		for i in _cast:
			var x := 626 - i*110.0 + _cast*34
			if _state.get("direction",1)<0:
				x = 1280 - x
			_hero(i,Vector2(x,569 + (i%2)*26),181,"walk",_state.get("direction",1)<0)
	for i in 9:
		var x := fposmod(i*291-scroll*1.32, 2030)-384
		_img(SCENE+"bush",x, 655 + sin(3*i)*39,246,151, _light*Color("656157"))
	if side:
		var x := fposmod(130-scroll*1.6,2410)-365
		_img(SCENE+_tree,x-119,30,659,727, Color(_light*Color("575467"),.86))

func _camp() -> void:
	_img(SCENE+"tent1",584,343,221,156,_light)
	_img(SCENE+"tent0",930,306,288,210,_light)
	_img(SCENE+"packs",1045,510,104,74,_light)
	var fire := Vector2(846,584)
	for i in _cast:
		_hero(i, Vector2(739 if i%2==0 else 962,560+floori(i*.5)*27),182,"sit",i%2==1)
	_bloom(fire,335,Color(1,.45,.10,.4))
	_img(SCENE+"hearth",768,540,153,76,Color("fcbe8e"))
	_img(SCENE+"kettle",883,509,69,91,_light)
	for i in 22:
		var f := fposmod(_t*1.5+i*.043,1.0)
		var ember := fire + Vector2(26*sin(i*22+f*2)*(1-f),-18-f*62)
		var flame := Color(1,.87-.59*f,.28-.24*f,1-f)
		draw_circle(ember,17*(1-f),flame)
		_bloom(ember,44*(1-f),flame)
	for i in 18:
		var f := fposmod(_t*.38+i*.06,1)
		draw_circle(fire+Vector2(29*sin(i+f*6)+38*f,-f*230),1.6,Color(1,.67,.27,1-f))

func _battle() -> void:
	for i in _cast:
		_hero(i,Vector2(565 - i*95 + 24*sin(_t*4+i),566+i%2*42),192,"fight")
	var foe: String = _state.get("foe","wolf")
	if foe not in ["wolf","thug","bow","chief","boar","merc","root","shard","bird","stone","toad"]:
		foe = "wolf"
	var pos := Vector2(802+63*cos(_t*4),555)
	var ix := int(_t*6)%4
	_shadow(pos,75)
	draw_texture_rect_region(_tex("foes/"+foe),Rect2(pos.x-143,pos.y-263,286,286),Rect2(ix*432,864,432,432), _light)

func _shadow(pos: Vector2, size: float) -> void:
	_bloom(pos, size, Color("332b27a1"))
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU*i/20
		points.append(pos+Vector2(sin(a),cos(a)*.22)*size)
	draw_colored_polygon(points,Color("22222b67"))

func _hero(i: int, feet: Vector2, size: float, pose: String, flip:=false) -> void:
	var id: String = ["scout_hm","guard_hf_spear","bers_hm_sword"][int(_state.get("hero",0))] if i==0 else PEOPLE[i]
	var frame := int(_t*9+i*3)
	var tint := _light.lerp(Color("ffeacd"),.35)
	_shadow(feet,size*.27)
	var dest := Rect2(feet.x-size*.5,feet.y-size*.957,size,size)
	if flip:
		dest.size.x *= -1
	if pose=="back":
		draw_texture_rect_region(_tex("backs/"+id),dest,Rect2(int(_t*3+i)%6*320,0,320,320),tint)
		return
	match pose:
		"sit": frame = 20+int(_t+i)%2
		"fight": frame = 16+frame%4
		_: frame = frame%8 if _state.moving else 8+frame%8
	draw_texture_rect_region(_tex("looks/"+id),dest,LookSheet.hero_cell(frame),tint)

func _atmosphere() -> void:
	if _state.weather == "clear":
		_bloom(Vector2(480,_base-244),428,Color(1,.84,.42,.16*(1-_night)))
	for i in 90:
		var speed := 430 if _state.weather=="rain" else (53 if _state.weather=="snow" else 13)
		var p := Vector2(fposmod(i*147+_t*speed*.2+24*sin(i+_t),1280),fposmod(i*573+_t*speed,720))
		if _state.weather=="rain":
			draw_line(p,p-Vector2(4,17),Color(1,1,1,.35),1.2)
		elif _state.weather=="snow":
			draw_circle(p,2.1,Color(1,1,1,.75))
		elif p.y>414:
			draw_circle(p,1.5,Color(1,.91,.38,.7*absf(sin(_t*2+i))))

func _windmill(x: float, y: float, h: float) -> void:
	var top := Vector2(x,y-107*h)
	var lower := Vector2(x,y+4)
	var wall := PackedVector2Array([top-Vector2(21,0)*h,top+Vector2(21,0)*h,lower+Vector2(36,0)*h,lower-Vector2(36,0)*h])
	draw_colored_polygon(wall, _light*Color("f0d4a9"))
	draw_colored_polygon(PackedVector2Array([wall[0],top-Vector2(0,36*h),wall[1]]), _light*Color("934434"))
	var hub := top+Vector2(0,h*24)
	for i in 4:
		var tip := Vector2.from_angle(_t*.54+i*PI/2)*h
		var fa := tip.orthogonal()
		var sail := PackedVector2Array([hub+tip*21,hub+tip*84,hub+tip*84+fa*16,hub+tip*28+fa*12])
		draw_colored_polygon(sail,_light*Color("fff2ce"))
		draw_line(hub,hub+tip*86, _light*Color("633932"),4)
		for j in range(32,84,9):
			draw_line(hub+tip*j,hub+tip*j+fa*14, _light*Color("ad774d"),1)
	draw_circle(hub,8,_light*Color("7d4135"))

func _terraces(front: float) -> void:
	for layer in 5:
		var y := front - 142 + 27*layer
		var left := 1032 - 101 * layer
		var color := _light * Color("7b8948").lerp(Color("9ea54f"),(layer%2))
		for i in 38:
			var p := Vector2(left+i*28,y + 10*cos(i*.4))
			draw_rect(Rect2(p,Vector2(30,42)),_light*Color("907756"))
			draw_rect(Rect2(p-Vector2(0,3),Vector2(30,6)),_light*Color("dfc79a"))
			_img(SCENE+"bush",p.x-10,p.y-21,51,25,color)

func _viaduct(front: float,h: float) -> void:
	for i in 8:
		var x := _focus - (705-i*75)*h
		var y := front - (63+sin(i*.42)*9)*h
		var line := _light*Color("866652")
		var stone := _light*Color("e5c796")
		var centre := Vector2(x + 37.5*h, y + 42*h)
		draw_rect(Rect2(x-5,y,13*h,68*h),line)
		draw_rect(Rect2(x-2,y,10*h,65*h),stone)
		draw_arc(centre,36*h,PI,TAU,24,line,13*h,true)
		draw_arc(centre,37*h,PI,TAU,24,stone,9*h,true)
		draw_rect(Rect2(x-6,y-3,86*h,11*h),line)
		draw_rect(Rect2(x-5,y-6,85*h,10*h),stone)

func _millpond() -> void:
	var water := _base - 35
	var band := Rect2(0,water,1280,32)
	draw_rect(band, Color("7aa9c1") * _light)
	for i in 55:
		var p := Vector2(fposmod(i*139+sin(_t*1.5+i)*6,1280), water+fposmod(i*73,30))
		draw_line(p,p+Vector2(6+i%33,0),Color(_light,.68),1.4)
	for i in 19:
		var x := i * 73
		_img(SCENE+"bush",x,water+24,84,15,_light)
	if _state.season != 2 or _state.time < 5 or _state.time > 8:
		return
	for i in 24:
		var f := _dawn - i*.07
		var rise := smoothstep(0,3.7,f)
		var x := lerpf(780+19*i, 826+130*sin(f*.28)+ (i-12)*22,rise)
		var y := water+13+i%8-rise*(226+45*sin(f*.9)-absf(12-i)*8)
		var body := Vector2(x,y)
		var flap := sin(_t*7+i*.34)
		var wing := (1.0+rise)*6.0
		var shape := PackedVector2Array([body+Vector2(-wing,flap*wing),body+Vector2(-wing*.44,-3),body,body+Vector2(wing*.5,-3),body+Vector2(wing,flap*wing)])
		draw_polyline(shape, Color("584459"),4,true)
		draw_polyline(shape, Color("fffdf1"),2.6,true)
