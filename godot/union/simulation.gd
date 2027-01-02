extends RefCounted
## Rules of the journey. All persistent state (including unfinished encounters)
## lives in d. UI views and cinematics do not advance the simulation.
const Routes = preload("res://union/routes.gd")
const SEASONS = ["Весна","Лето","Осень","Зима"]
const TOWNS = [0,2,5,6,10,13,15,16]
const CAPTAINS = ["Дарьян","Вера","Стефан"]
const FACES = ["darian","vera","stefan"]
const TRAITS = ["Следопыт · видит следы издалека","Лекарь · лечит две раны за раз","Дружинник · сильнее в бою"]
const TUNE = {"pace":21.43,"rush":1.65,"zoom":1.0,"drain":3.5,"reach":1.0,"traffic":1.0,"chase":2.2,"supply":1.0,"size":1.0,"sight":1.0}
var tune := TUNE.duplicate()
var atlas := Routes.load_atlas()
var d:Dictionary
var notice := ""
var notice_left := 0.0
var context := ""
var hint := ""
var actors := []

func _init():
	start(0)

func start(hero:int):
	d = {
		"hero":hero,"party":[CAPTAINS[hero]],"gold":16,"food":8,"med":1,"wounds":0,
		"hours":8.0,"meal":0.0,"fatigue":0.0,"mode":"road","node":-1,"edge":11,
		"p":0.39,"dir":-1,"cost":7.0,"fast":false,"intro":true,
		"known":[0,10],"detailed":false,"visited":[],"flags":{},"book":[],
		"escort":false,"cart":{},"cart_dir":1,"skirmish":"idle","timer":0.0,
		"job":false,"letter":false,"detour":0.0,"step":0,"lair_origin":0.0,
		"safe_until":{},"pursuit":{},"foe":"","hp":0,"strength":0,"round":0,
		"weather":"","victories":0,"at_camp":false,"campaign":1
	}
	notice = ""
	notice_left = 0
	log_event(d.party[0]+" выходит к Вельмару.")
	refresh()

func day()->int:
	return int(d.hours/24.0)+1

func season()->int:
	return (2+int((day()-1)/15.0))%4

func hour()->float:
	return fposmod(d.hours,24.0)

func sky()->String:
	if d.weather!="": return d.weather
	if int(d.hours/8.0)%5==2: return "snow" if season()==3 else "rain"
	return "clear"

func name_at(id:int)->String:
	return atlas.nodes[id].name

func next_node()->int:
	var e:Dictionary = atlas.edges[d.edge]
	return e.b if d.dir==1 else e.a

func pos()->Vector2:
	var spot:=Routes.point(atlas,d.edge,d.p)
	if d.detour<=0: return spot
	return spot.lerp(Routes.point(atlas,d.edge,0.48)+Vector2(5,27),d.detour)

func tell(message:String):
	notice = message
	notice_left = 4.0

func log_event(message:String):
	d.book.push_front("День %d   ·   %s" % [day(),message])

func mark(key:String,message:String):
	if d.flags.has(key): return
	d.flags[key]=true
	log_event(message)
	tell(message)

func clock(h:float,walking:bool):
	var before := season()
	d.hours += h
	if walking:
		var rate:float = tune.drain*(2.1 if d.fast else 1.0)
		if atlas.edges[d.edge].trail: rate *= 1.2
		if sky()!="clear": rate *= 1.12
		if d.food==0: rate *= 1.4
		d.fatigue = minf(100,d.fatigue+h*rate)
	d.meal += h*tune.supply
	while d.meal>=12.0:
		d.meal -= 12.0
		d.food = maxi(0,d.food-d.party.size())
	if season()!=before: log_event("Наступает "+SEASONS[season()]+".")
	if d.skirmish=="active":
		d.timer -= h
		if d.timer<=0:
			d.skirmish="escaped" if d.strength>=4 else "lost"
			log_event("Уцелевшие ушли к печам." if d.skirmish=="escaped" else "Караван разбит. На дороге остались тюки.")
			if d.edge==11: tell("У дороги стихли крики.")
	if d.node==17 and season()==2 and hour()>=5 and hour()<8:
		mark("birds","На рассвете над мельницей поднялась белая стая.")

func leave(edge:int):
	var hours := Routes.hours(atlas,edge,season())
	var e:Dictionary = atlas.edges[edge]
	if hours<0 or not d.node in [e.a,e.b]: return
	d.cost=hours
	d.dir=1 if d.node==e.a else -1
	d.p=0.0 if d.dir==1 else 1.0
	d.edge=edge
	d.mode="road"
	d.node=-1
	d.fast=false
	d.escort=false
	notice_left=0
	refresh()

func arrive():
	d.p=1.0 if d.dir>0 else 0.0
	d.node=next_node()
	d.intro=false
	d.fast=false
	if d.escort:
		d.escort=false
		log_event("Расстались с караваном · "+name_at(d.node))
	d.mode="town" if d.node in TOWNS else "fork"
	if not d.node in d.known: d.known.append(d.node)
	if not d.node in d.visited:
		d.visited.append(d.node)
		log_event("Впервые в пути · "+name_at(d.node))
	if d.node==10 and d.skirmish=="saved":
		mark("thanks","В Орене нас узнал спасённый возница.")
	if d.node==17: clock(0,false)

func cart_state()->Dictionary:
	var key := str(d.edge)
	if not d.cart.has(key):
		d.cart[key]={"p":0.0 if d.intro else (0.26 if d.dir>0 else 0.74),"dir":1 if d.intro else -d.dir,"last":d.hours}
	var c:Dictionary=d.cart[key]
	if d.escort:
		c.p=d.p
		c.dir=d.dir
	else:
		var v := fposmod(float(c.p if c.dir>0 else 2.0-c.p)+(d.hours-c.last)*1.35*tune.traffic/d.cost,2.0)
		c.p=1.0-absf(1.0-v)
		c.dir=1 if v<1.0 else -1
	c.last=d.hours
	return c

func actor(kind:String,p:float,label:String,offset:=Vector2.ZERO):
	var spot := Routes.point(atlas,d.edge,p)+offset
	if spot.distance_to(pos())<120*tune.sight:
		actors.append({"pos":spot,"kind":kind,"label":label})

func action(id:String,message:String):
	if context=="":
		context=id
		hint=message

func refresh():
	actors.clear()
	context=""
	hint=""
	if d.mode!="road" and d.mode!="lair": return
	if d.step!=0 or d.mode=="lair":
		actor("lair",0.48,"Каменный зев",Vector2(5,27))
		return
	var c := cart_state()
	if d.edge==11 and not d.intro and not d.flags.has("cleared"):
		if d.skirmish=="active":
			actor("battle",0.57,"Нападение")
			if absf(d.p-0.57)*d.cost<=1.45*tune.reach and d.skirmish=="active":
				action("aid","Чудовища напали на обоз. Можно пройти мимо.")
		elif d.skirmish=="lost":
			actor("track",0.57,"Брошенный груз")
	if d.edge==12:
		var dist:float= absf(d.p-0.48)*d.cost
		if d.flags.has("cleared") or d.flags.has("found"):
			actor("lair",0.48,"Каменный зев",Vector2(5,27))
		if dist<(2.8 if d.hero==0 or d.flags.has("clue") else 1.9)*tune.sight:
			actor("track",0.48,"К логову" if d.flags.has("cleared") else "Следы")
			if dist<1.35*tune.reach: action("track","Тропа к пустому логову." if d.flags.has("cleared") else "У двух белых камней видны следы, ведущие в лес.")
	if d.escort:
		actor("caravan",d.p,"",Vector2(7,2))
	elif tune.traffic>0 and not atlas.edges[d.edge].trail and (d.edge!=11 or d.intro or d.skirmish=="saved"):
		actor("caravan",c.p,"Караван")
		if absf(c.p-d.p)*d.cost<0.96*tune.reach and not d.intro: action("join","Караван идёт к месту «%s». Попутный ход быстрее." % name_at(atlas.edges[d.edge].b if c.dir>0 else atlas.edges[d.edge].a))
	var e_id:int=d.edge
	if e_id in [1,3,6,7,10,15,19,21,23,29]:
		var kind:String=["patrol","company","deer"][e_id%3]
		var x:=fposmod(d.hours*0.09+0.19,2)
		actor(kind,1-absf(1-x),{"company":"Странники","patrol":"Дозор","deer":"Лани"}[kind])
		if kind!="deer" and absf(d.p-(1-absf(1-x)))*d.cost<1.15*tune.reach:
			action("talk","Встречные знают эти места.")
	if e_id in [0,4,8,13,16,20,22,25,27,31] and not d.flags.has("safe"+str(e_id)):
		actor("beast",0.64,"Зверь у тропы")
		if absf(d.p-0.64)*d.cost<1.6: action("hunt","Зверь охраняет проход. Развернись или вступи в бой.")
	if e_id in [2,5,14,24,28,30] and not d.flags.has("safe"+str(e_id)):
		actor("bandit",d.pursuit.get(str(e_id),0.5),"Разбойники")
	if d.pursuit.has(str(e_id)) and not d.flags.has("safe"+str(e_id)):
		hint="Погоня! Попробуй уйти ускоренным ходом."

func join():
	var c:=cart_state()
	d.escort=true
	d.dir=c.dir
	d.fast=false
	tell("Вы присоединились к обозу. При нападении бой начнётся сразу.")

func tick(dt:float):
	if d.mode!="road":return
	notice_left=maxf(0,notice_left-dt)
	var h:float=dt*(0.39*7.0/10.0 if d.intro else 1.0/tune.pace)
	var speed:=1.35 if d.escort else (float(tune.rush) if d.fast else 1.0)
	if d.fatigue>=85 and not d.escort: speed*=0.73
	if d.step!=0:
		h=minf(h,absf((1.0 if d.step>0 else 0.0)-d.detour)*1.25/speed)
		d.detour=clampf(d.detour+h*speed*d.step/1.25,0,1)
		clock(h,true)
		if d.detour>=0.99999 and d.step>0:
			d.mode="lair"
			d.step=0
			mark("found","Мы нашли Каменный зев над дорогой.")
		elif d.detour<=0.00001 and d.step<0:
			d.detour=0
			d.step=0
			d.mode="junction"
		refresh()
		return
	var left:float=(1.0-d.p if d.dir>0 else d.p)*d.cost
	h=minf(h,left/speed)
	var old:float=d.p
	d.p=clampf(d.p+h*speed*d.dir/d.cost,0,1)
	clock(h,true)
	if d.edge==11 and not d.intro and not d.flags.has("cleared"):
		if d.skirmish=="idle" and absf(d.p-0.57)<0.42:
			d.skirmish="active"
			d.timer=3.7
			d.strength=3+day()%2
		if d.escort and d.skirmish=="active" and absf(d.p-0.57)<0.06: fight("aid")
	var key := str(d.edge)
	if not d.flags.has("safe"+key) and d.hours>=d.safe_until.get(key,0.0):
		if d.edge in [0,4,8,13,16,20,22,25,27,31] and (old-0.64)*(d.p-0.64)<=0:
			fight("beast")
		if d.edge in [2,5,14,24,28,30]:
			var x:float=d.pursuit.get(key,0.5)
			if absf(x-d.p)*d.cost<tune.chase:
				x=move_toward(x,d.p,h*1.15/d.cost)
				d.pursuit[key]=x
				if absf(x-d.p)<0.025: fight("bandit")
			else: d.pursuit.erase(key)
		if d.edge==26 and (old-0.45)*(d.p-0.45)<=0: fight("ambush")
	if d.mode=="road" and left<=h*speed+0.00001: arrive()
	refresh()

func fight(kind:String):
	d.foe=kind
	if kind=="aid": d.skirmish="engaged"
	d.mode="battle"
	d.hp=10 if kind=="lair" else 7
	d.round=0
	d.fast=false

func strike():
	d.round+=1
	d.hp-=2+d.party.size()-1+int(d.hero==2)+int(d.foe=="aid")
	if d.hp<=0:
		d.victories+=1
		if d.foe=="aid":
			d.skirmish="saved"
			d.cart["11"]={"p":d.p,"dir":1,"last":d.hours}
			mark("saved","Мы отстояли обоз у Трёх печей.")
		elif d.foe=="lair":
			mark("cleared","Каменный зев очищен. Угроза миновала.")
		else:
			mark("safe"+str(d.edge),"Свободная дорога · "+name_at(next_node()))
		d.mode="won"
	elif d.round%2==0:
		d.wounds+=1
		if d.wounds>=d.party.size()+1: retreat(true)

func retreat(defeat:=false):
	if d.foe=="aid": d.skirmish="lost"
	d.escort=false
	d.fast=false
	if d.foe!="lair":
		d.dir *= -1
		d.safe_until[str(d.edge)]=d.hours+1.8
		d.pursuit.erase(str(d.edge))
	if defeat:
		d.gold=maxi(0,d.gold-4)
		d.wounds=d.party.size()
	d.mode="lost"
	log_event("Отступили с потерями." if defeat else "Капитан приказал отойти.")
