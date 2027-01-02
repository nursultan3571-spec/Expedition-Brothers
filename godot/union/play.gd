extends Node
## Orchestrates the live map, modal views and model. Overlays freeze travel.
const Sim = preload("res://union/simulation.gd")
const Story = preload("res://union/story.gd")
const SLOT = "user://union-v1.save"
const SETTINGS = "user://union-tuning.cfg"
var sim := Sim.new()
var world = preload("res://union/world.gd").new()
var pano = preload("res://union/panorama.gd").new()
var ui = preload("res://union/ui.gd").new()
var tuning = preload("res://union/ui/tuning.gd").new()
var overlay := "title"
var history:Array[String]=[]
var side:=false
var message:=""
var flight:=0.0
var combat:=0.0
var ambient:=AudioStreamPlayer.new()
var fx:=AudioStreamPlayer.new()
var ambience:=""
var save_path:=SLOT
var d:Dictionary:
	get: return sim.d

func _ready():
	for n in [world,pano,ui,tuning,ambient,fx]: add_child(n)
	tuning.hide()
	tuning.command.connect(debug_action)
	tuning.changed.connect(tune)
	ui.action.connect(act)
	ambient.finished.connect(func(): ambient.play())
	var prefs:=ConfigFile.new()
	if prefs.load(SETTINGS)==OK:
		for key in Sim.TUNE: sim.tune[key]=prefs.get_value("travel",key,Sim.TUNE[key])
	refresh()

func sound(id:String):
	fx.stream=load("res://audio/"+id+".ogg")
	fx.volume_db=-12
	fx.play()

func refresh():
	sim.refresh()
	ui.render(Story.view(sim,overlay,side,message,FileAccess.file_exists(save_path)))
	var track:="fire" if overlay=="camp" else ("road" if overlay=="" and d.mode=="road" else "wind")
	if ambience!=track:
		ambience=track
		ambient.stream=load("res://audio/"+track+".ogg")
		ambient.volume_db=-14
		ambient.play()
	present()

func present():
	var moving:bool=overlay=="" and d.mode=="road" and not tuning.visible
	var hour:=sim.hour()
	var id:int=d.node if d.node>=0 else sim.next_node()
	var view:=""
	if overlay=="title": view="town"
	elif overlay=="camp": view="camp"
	elif d.mode in ["battle","lost","won"]: view="battle"
	elif d.mode=="town" or d.node==17: view="town"
	elif side and d.mode=="road": view="side"
	if overlay=="arrival" and flight>=0.8: view="arrival"
	var active:bool=overlay=="arrival" and flight<1.1
	world.visible=view=="" or active
	pano.visible=view!=""
	var dir:float=d.dir
	var zoom:float=sim.tune.zoom
	if active: zoom*=1+smoothstep(0,1.1,flight)*1.85
	var st:={"position":sim.pos(),"zoom":zoom,"actors":sim.actors,"time":hour,"season":sim.season(),"weather":sim.sky(),"hero":d.hero,"party":d.party.size(),"moving":moving,"direction":dir,"known":d.known,"size":sim.tune.size}
	if world.visible:
		st.direction=dir*signf(sim.atlas.edges[d.edge].path[-1].x-sim.atlas.edges[d.edge].path[0].x)
		world.show_world(st)
	if pano.visible:
		st.mode=view
		st.direction=dir
		st.name=sim.name_at(id)
		st.progress=clampf((flight-0.8)/5.2,0,1)
		st.paused=overlay in ["pause","map","menu","journal"] or tuning.visible
		st.foe={"bandit":"thug","ambush":"bow","lair":"boar"}.get(d.foe,"wolf")
		pano.modulate.a=smoothstep(0.8,1.1,flight) if active else 1.0
		pano.present(st)
	var place:String=sim.name_at(id)
	if d.node<0:
		place="Каменный зев" if d.detour>0 else "→ "+place
	ui.status("%s   ·   %s %d   ·   %02d:%02d"%[place,Sim.SEASONS[sim.season()],1+(sim.day()-1)%15,int(hour),int(hour*60)%60],
		"Люди %d    Монеты %d    Еда %d    Лекарства %d    Усталость %d%%"%[d.party.size(),d.gold,d.food,d.med,d.fatigue])

func _process(delta:float):
	if tuning.visible: return
	var dt:=minf(delta,0.25)
	if overlay=="arrival":
		flight+=dt
		if flight>6.6: act("skip")
	elif overlay=="" and d.mode=="road":
		var old:=sim.context+sim.hint+str(sim.notice_left>0)
		var unseen:bool=not sim.next_node() in d.visited
		sim.tick(dt)
		if d.node in [0,10,5,6,13,17] and unseen:
			flight=0
			overlay="arrival"
			sound("reveal")
		if d.mode=="battle": combat=0
		if d.mode!="road" or old!=sim.context+sim.hint+str(sim.notice_left>0):
			refresh()
			return
	elif overlay=="" and d.mode=="battle":
		combat+=dt
		if combat>=1.12:
			combat=0
			sim.strike()
			sound("good" if d.mode=="won" else "hit")
			refresh()
			return
	if overlay!="map": present()

func push(page:String):
	history.append(overlay)
	overlay=page

func clear_page():
	history.clear()
	overlay=""
	message=""

func spend(amount:int)->bool:
	if d.gold<amount:
		message="Не хватает монет. Во дворе можно подработать."
		return false
	d.gold-=amount
	return true

func save_game():
	var f:=FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if f==null: return false
	f.store_var([1,d,side])
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))==OK

func restore():
	var f:=FileAccess.open(save_path,FileAccess.READ)
	if f==null: return false
	var data=f.get_var(false)
	if not data is Array or data.size()!=3 or data[0]!=1 or not data[1] is Dictionary: return false
	for k in d:
		if not data[1].has(k): return false
	sim.d=data[1]
	side=data[2]
	combat=0
	sim.notice_left=0
	clear_page()
	return true

func act(id:String):
	message=""
	sound("click")
	if id.begins_with("pick"):
		sim.start(int(id.right(1)))
		clear_page()
		side=false
	elif id.begins_with("go"):
		sim.leave(int(id.substr(2)))
		clear_page()
	elif id in ["chief","inn","trade","look","menu","journal","camp","routes","map"]:
		push(id)
	else:
		match id:
			"back": overlay=history.pop_back() if not history.is_empty() else ""
			"pause": overlay="" if overlay=="pause" else "pause"
			"new": clear_page(); overlay="title"
			"save": message="Путь сохранён." if save_game() else "Ошибка сохранения."
			"load":
				if not restore(): message="Сохранение недоступно."
			"skip": clear_page()
			"fast": d.fast=not d.fast
			"side": side=not side
			"turn":
				d.intro=false
				if d.step!=0: d.step*=-1
				else: d.dir*=-1
			"closed": message="Сейчас переправа или проход закрыты. Выбери другую дорогу."
			"chart":
				d.detailed=true
				sim.mark("chart","На пергамент легли дороги Союза.")
				message=sim.notice
			"contract":
				d.job=true
				d.flags.clue=true
				sim.log_event(Story.JOB)
				message="Поручение записано в Летопись."
			"collect":
				if not d.flags.has("paid") and d.flags.has("cleared"):
					d.gold+=24
					d.job=false
					sim.mark("paid","Вельмар выплатил 24 монеты за безопасную дорогу.")
					message=sim.notice
			"letter": d.letter=true; message="Печать ещё тёплая. Письмо ждут на пристани Орены."
			"deliver":
				if d.letter:
					d.letter=false
					d.gold+=9
					sim.mark("delivered","Письмо вручено. В казне на 9 монет больше.")
					message=sim.notice
			"hire":
				var ally:String=Story.ALLIES[d.node]
				if not ally in d.party and d.party.size()<3 and spend(5):
					d.party.append(ally)
					sim.log_event(ally+" теперь с нами.")
					message=ally+" берёт дорожную сумку. «Я знаю этот край»."
			"rumor":
				d.flags.rumor=true
				message=Story.BIRDS
			"work":
				sim.clock(4,false)
				d.gold+=4
				message="Четыре часа за разгрузкой. +4 монеты."
			"food":
				if spend(3): d.food+=4; message="В сумке ещё четыре порции."
			"med":
				if spend(4): d.med+=1; message="Запас лекарств пополнен."
			"heal":
				if d.wounds>0 and d.med>0:
					d.wounds=maxi(0,d.wounds-(2 if d.hero==1 else 1))
					d.med-=1
					message="Повязки наложены."
				else: message="Некого лечить." if d.wounds==0 else "Нечем перевязать."
			"rest","sleep","nap":
				var h:=3 if id=="nap" else 8
				d.escort=false
				sim.clock(h,false)
				d.fatigue=maxf(0,d.fatigue-h*(9 if d.food else 5))
				clear_page()
				if d.node==17 and sim.hour()>=5 and sim.hour()<8 and sim.season()==2:
					overlay="arrival"
					flight=1.1
			"talk":
				sim.tell("«От Трёх печей к Орене держись двух белых камней»." if not d.flags.has("cleared") else "«После вашей охоты на дороге тихо».")
				d.flags.clue=true
				if not d.flags.has("cleared"): sim.mark("tip","Встречные указали на два белых камня по дороге в Орену.")
			"join": sim.join()
			"drop": d.escort=false; sim.tell("Караван продолжает путь.")
			"track":
				d.escort=false
				d.lair_origin=d.p
				d.step=1
				clear_page()
			"attack","hunt","aid":
				sim.fight({"attack":"lair","hunt":"beast","aid":"aid"}[id])
				combat=0
				clear_page()
			"return": d.step=-1; d.mode="road"
			"west","east":
				d.dir=-1 if id=="west" else 1
				d.mode="road"
			"flee": sim.retreat()
			"ride":
				d.dir=1
				d.escort=true
				d.mode="road"
			"after":
				d.mode="lair" if d.foe=="lair" else "road"
	refresh()

func _input(event:InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key:int=event.physical_keycode
	if key==KEY_F3 or (tuning.visible and key==KEY_ESCAPE):
		if tuning.visible: debug_action("close")
		else: tuning.open(sim.tune)
	elif tuning.visible or overlay=="title": return
	elif overlay=="arrival":
		if key in [KEY_SPACE,KEY_ESCAPE,KEY_ENTER]: act("skip")
	elif key==KEY_ESCAPE: act("back" if overlay!="" else "menu")
	elif key==KEY_F5:
		if overlay!="menu": push("menu")
		act("save")
	elif key==KEY_F9 and FileAccess.file_exists(save_path): act("load")
	elif key==KEY_M and overlay=="map": act("back")
	elif overlay in ["","pause"]:
		if key==KEY_M: act("map")
		elif key==KEY_J: act("journal")
		elif key==KEY_SPACE and d.mode=="road": act("pause")
		elif key==KEY_V and d.mode=="road": act("side")
		elif key==KEY_C and d.mode in ["road","fork","junction","lair"]: act("camp")
		else: return
	else: return
	get_viewport().set_input_as_handled()

func tune(key:String,value:float):
	sim.tune[key]=value
	present()

func debug_action(id:String):
	if id=="reset":
		sim.tune=Sim.TUNE.duplicate()
		tuning.open(sim.tune)
		return
	if id=="close":
		var cfg:=ConfigFile.new()
		for key in sim.tune: cfg.set_value("travel",key,sim.tune[key])
		cfg.save(SETTINGS)
	elif id in ["clear","rain","snow","auto"]: d.weather="" if id=="auto" else id
	elif id=="season": d.hours+=360.0
	elif id in ["dawn","night"]: d.hours+=fposmod((6.0 if id=="dawn" else 22.0)-sim.hour(),24)
	else:
		clear_page()
		side=false
		sim.start(0)
		d.intro=false
		d.detailed=true
		d.party.append("Мира")
		match id:
			"encounter": d.p=0.29; d.dir=1
			"tracks": d.node=15; sim.leave(12); d.p=0.38
			"ambush": d.node=11; sim.leave(26); d.p=0.42
			"arrival": d.p=0; sim.arrive(); flight=0; overlay="arrival"
			"dam":
				d.node=17
				d.mode="fork"
				d.hours=6
				d.known.append(17)
				sim.clock(0,false)
	tuning.hide()
	refresh()
