extends RefCounted
## Cards have no callbacks or side effects. All decisions go through play.act.
const R = preload("res://union/routes.gd")
const S = preload("res://union/simulation.gd")
const JOB := "Каменный зев · от Трёх печей в сторону Орены, у пары белых камней. За безопасную дорогу в Вельмаре обещали 24 монеты."
const BIRDS := "Осенью на Плотине до восьми утра отражение мельницы закрывает белое крыло. Лодочник советует ночевать у пруда."
const HEROES := ["Дарьян · следопыт","Вера · лекарь","Стефан · дружинник"]
const ALLIES := {0:"Лада",10:"Ян",15:"Мира",2:"Эсса",5:"Клим",6:"Алия",13:"Фальк",16:"Рута"}
const ACTIONS := {"track":"По следам","hunt":"Атаковать","aid":"Вмешаться","join":"Сопровождать","talk":"Заговорить"}
const FOES := {"aid":"Волки у обоза","lair":"Хозяин логова","ambush":"Засада у скал","bandit":"Лихие люди","beast":"Хищник на дороге"}

static func clues(d:Dictionary)->String:
	var notes:PackedStringArray=[]
	if d.job or (d.flags.has("cleared") and not d.flags.has("paid")):
		notes.append("За наградой в Вельмар." if d.flags.has("cleared") else JOB)
	elif d.flags.has("clue") and not d.flags.has("cleared"): notes.append("Два белых камня между Тремя печами и Ореной.")
	if d.letter: notes.append("Передать письмо в Орене. Плата 9 монет.")
	if d.flags.has("rumor"): notes.append(BIRDS)
	if not d.detailed: notes.append("Подробное полотно есть у городского головы.")
	return "\n".join(notes)

static func roads(sim)->Array:
	var choices:=[]
	var d:Dictionary=sim.d
	for i in sim.atlas.edges.size():
		var edge:Dictionary=sim.atlas.edges[i]
		if not d.node in [edge.a,edge.b]: continue
		var dest:int=edge.b if d.node==edge.a else edge.a
		var hours:=R.hours(sim.atlas,i,sim.season())
		var label:String=sim.name_at(dest) if d.detailed or dest in d.known or not edge.trail else "Неизвестная тропа"
		label+="   ·   "+("тропа" if edge.trail else "тракт")
		if hours<0:
			choices.append(["closed",label+"   ×   закрыто"])
		else:
			choices.append(["go"+str(i),label+"   "+str(int(hours))+" ч"])
	return choices

static func view(sim,overlay:String,side:bool,message:String,can_load:bool)->Dictionary:
	var d:Dictionary=sim.d
	var mode:String=d.mode if overlay=="" else overlay
	var node:Dictionary=sim.atlas.nodes[d.node if d.node>=0 else sim.next_node()]
	var v:={"title":node.name,"subtitle":node.zone,"layout":"panel","hud":true,"body":"","buttons":[],"choices":[],"hint":"","atlas":sim.atlas,"known":d.known,"position":sim.pos(),"season":sim.season(),"clues":clues(d),"detailed":d.detailed}
	var c:Array=v.choices
	var b:Array=v.buttons
	match mode:
		"title":
			v.hud=false
			v.subtitle="Союз народов     /     0.1"
			v.title="Expedition Brothers"
			v.body="Тонкая нить на карте ведёт к воротам Вельмара. За ними начинается земля тысячи дорог.\n\nКто поведёт компанию?"
			if can_load: c.append(["load","Продолжить путешествие"])
			for i in 3: c.append(["pick"+str(i),HEROES[i]])
			v.hint="Пробел   Пауза       M   Пергамент       V   Панорама       F3   Настройка"
		"map": v.layout="map"
		"arrival":
			v.layout="none"
			v.hud=false
			b.append(["skip","Войти  ›"])
		"road","pause":
			v.layout="none"
			b.append(["pause","Продолжить" if mode=="pause" else "Пауза"])
			if d.escort: b.append(["drop","Покинуть обоз"])
			else:
				b.append(["fast","Обычный ход" if d.fast else "Ускориться"])
				b.append(["turn","Разворот"])
			b.append_array([["map","Карта"],["side","Сверху" if side else "Сбоку"],["camp","Лагерь"],["journal","Отряд"]])
			if sim.context!="": b.append([sim.context,ACTIONS[sim.context]])
			if mode=="pause": b.append(["menu","Меню"])
			v.hint=sim.notice if sim.notice_left>0 else sim.hint
			if mode=="pause": v.hint="Пауза    ·    "+(v.hint if v.hint!="" else "Время замерло. Можно свериться с картой.")
		"town":
			v.body=node.desc
			if d.node==10 and d.flags.has("thanks"): v.body+="\n«Вот кому мы обязаны жизнью!» — возница машет вам с причала."
			if d.node==0: c.append(["chief","Поговорить с главой"])
			if d.node==10 and d.letter: c.append(["deliver","Вручить письмо   ·   +9"])
			c.append(["inn","Заглянуть во двор" if d.node==15 else "Посетить трактир"])
			if d.node!=15: c.append(["trade","Рынок и лавка лекаря"])
			c.append(["routes","Выйти на дорогу   ›"])
		"routes","fork":
			v.body=node.desc if mode=="fork" else "Выбери направление. Время указано для обычного хода."
			if d.node==17 and d.flags.has("birds") and sim.season()==2 and sim.hour()<8: v.body="Взмах тысяч крыльев на мгновение заглушает колесо мельницы."
			c.append_array(roads(sim))
			if mode=="routes": c.append(["back","Вернуться в поселение"])
			else: c.append(["look","Осмотреться"])
		"look":
			v.subtitle="Места Союза"
			v.body=node.quiet
			if d.node==17: v.body+="\n"+BIRDS
			if d.node==18: v.body+="\nИз-под воды доносится одинокий звон."
			c.append(["back","К дороге"])
		"chief":
			v.title="Городской голова"
			v.body="На краю стола лежит полотно с дорогами Союза."
			if not d.detailed: c.append(["chart","Взять карту Союза"])
			if d.node==0:
				if d.flags.has("paid"): v.body+="\n«С ваших пор там ходят даже ночью»."
				elif d.flags.has("cleared"): c.append(["collect","Сообщить о логове   ·   +24"])
				elif not d.job:
					v.body+="\n«За Тремя печами пропадают лошади. Дальше, к Орене, ищи два белых камня. Зверь уходит в лес между ними»."
					c.append(["contract","Очистить логово   ·   24 монеты"])
				else: v.body+="\n"+JOB
				if not d.letter and not d.flags.has("delivered"): c.append(["letter","Взять письмо в Орену   ·   9 монет"])
			c.append(["back","Вернуться"])
		"inn":
			v.title="Крытый двор" if d.node==15 else "У дорожного огня"
			var ally:String=ALLIES.get(d.node,"Мира")
			v.body="Хозяйка разливает похлёбку. «Если в путь, поговори с моим проводником».\n"+node.quiet
			if not ally in d.party and d.party.size()<3: c.append(["hire","Взять в отряд · "+ally+"   −5"])
			c.append_array([["rumor","Послушать новости"],["rest","Переночевать   ·   8 ч"],["work","Помочь во дворе   ·   4 ч, +4"],["back","Вернуться"]])
		"trade":
			v.title="Торговая площадь"
			v.body="Провизия расходуется каждые полсуток, по порции на человека. Лекарства пригодятся у костра."
			c.append_array([["food","4 порции   ·   −3"],["med","Лекарство   ·   −4"],["back","Вернуться"]])
		"camp":
			v.title="У костра"
			v.subtitle="Привал  /  "+str(d.party.size())+" в отряде"
			v.body=("После отдыха вы покинете караван.\n" if d.escort else "")+"Огонь ложится на сухие ветки.\n"
			if d.party.size()>1:
				v.body+=d.party[1]+(" перебирает уцелевшую упряжь. «Как думаешь, добрались?»" if d.flags.has("saved") else " накрывает котелок. «Утром покажу тебе брод».")
			else: v.body+="Вдалеке перекликаются ночные птицы."
			c.append_array([["heal","Перевязать раны   ·   1 лекарство"],["sleep","Выспаться   ·   8 ч"],["nap","Короткий отдых   ·   3 ч"],["back","Свернуть лагерь"]])
		"lair":
			v.title="Каменный зев"
			v.subtitle="В стороне от тракта"
			v.body="На осыпи видны свежие следы. За тёмной щелью в камне слышен низкий рык."
			if not d.flags.has("cleared"): c.append(["attack","Войти в логово"])
			else: v.body="Зверь больше не вернётся. Между камней пробивается свет."
			c.append(["return","Идти обратно по следам"])
		"junction":
			v.title="Снова на тракте"
			v.body="Лес остаётся за спиной. Куда теперь?"
			c.append_array([["west","К Трём печам"],["east","К Орене"]])
		"battle","won","lost":
			v.title=FOES.get(d.foe,"Схватка")
			v.subtitle="Бой   /   "+str(d.round)+" ход"
			if mode=="battle":
				v.body="Противник    "+("◆".repeat(maxi(d.hp,0)))+"\nРаны отряда    "+str(d.wounds)+"\n\nОтряд сражается самостоятельно."
				c.append(["flee","Отойти"])
			elif mode=="won":
				v.title="Победа"
				v.body="«Если нам по пути, держитесь рядом», — возница поправляет сбрую." if d.foe=="aid" else "Опасность миновала. Путь свободен."
				if d.foe=="aid" and not d.escort: c.append(["ride","Идти с караваном к Трём печам"])
				c.append(["after","Продолжить путь"])
			else:
				v.title="Отход"
				v.body="Отряд отошёл. Проверь раны перед следующим боем."
				c.append(["after","Вернуться к отряду"])
		"journal":
			v.title="Летопись"
			v.subtitle="   ·   ".join(d.party)
			v.portrait="res://art/heroes/"+S.FACES[d.hero]+"_big.webp"
			v.body=S.TRAITS[d.hero]+"\nПобеды  "+str(d.victories)+"    Раны  "+str(d.wounds)+"\n"+clues(d)+"\n\n"+"\n".join(d.book)
			c.append(["back","Вернуться"])
		"menu":
			v.layout="center"
			v.title="Путевой дневник"
			v.subtitle="Expedition Brothers"
			v.body="Пробел — пауза   ·   M — карта   ·   V — смена камеры\nC — лагерь   ·   J — летопись   ·   F3 — настройки\nF5 — сохранить   ·   F9 — загрузить"
			c.append(["save","Сохранить"])
			if can_load: c.append(["load","Загрузить"])
			c.append_array([["new","К выбору капитана"],["back","Вернуться"]])
	if message!="": v.body+=("\n\n"+message)
	if mode in ["town","fork","routes","junction","lair"]:
		b.append_array([["map","Карта"],["journal","Отряд"],["menu","Меню"]])
		if mode in ["fork","junction","lair"]: b.append(["camp","Лагерь"])
	return v
