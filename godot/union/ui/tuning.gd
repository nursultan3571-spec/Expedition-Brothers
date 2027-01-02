extends ColorRect
signal command(id:String)
signal changed(key:String,value:float)

const FIELDS=[
	["pace","Секунд на час пути",1,35,.1],["rush","Ускоренный ход",1.1,3,.05],
	["zoom","Камера сверху",.6,1.8,.05],["size","Размер отряда",.65,1.6,.05],
	["drain","Усталость за час",0,8,.1],["supply","Расход еды",0,3,.1],
	["traffic","Скорость караванов",0,2,.1],["sight","Обзор",.5,2,.05],
	["reach","Доступность действий",.5,1.5,.05],["chase","Погоня",.3,5,.1]]
func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color=Color("101b21ee")
	add_theme_font_override("font",preload("res://art/fonts/PT_Serif-Web-Regular.ttf"))

func open(tune:Dictionary):
	show()
	for n in get_children():
		remove_child(n)
		n.queue_free()
	var grid:=VBoxContainer.new()
	add_child(grid)
	grid.set_anchors_and_offsets_preset(PRESET_CENTER)
	grid.grow_horizontal=GROW_DIRECTION_BOTH
	grid.grow_vertical=GROW_DIRECTION_BOTH
	grid.add_theme_constant_override("separation",9)
	label(grid,"F3     /     НАСТРОЙКА ПУТЕШЕСТВИЯ",560)
	for field in FIELDS:
		var row:=HBoxContainer.new()
		grid.add_child(row)
		label(row,field[1],225)
		var slider:=HSlider.new()
		row.add_child(slider)
		slider.custom_minimum_size.x=400
		slider.min_value=field[2]
		slider.max_value=field[3]
		slider.step=field[4]
		slider.value=tune[field[0]]
		var readout:=label(row,"  %.2f"%slider.value,90)
		slider.value_changed.connect(adjust.bind(field[0],readout))
	buttons(grid,{"auto":"По времени","clear":"Ясно","rain":"Дождь","snow":"Снег","season":"Сезон +","dawn":"Рассвет","night":"Ночь"})
	label(grid,"Проверка сцены заменит текущую партию. Файл сохранения останется.",600)
	buttons(grid,{"arrival":"Вельмар","encounter":"Нападение","tracks":"Следы","ambush":"Засада","dam":"Плотина"})
	buttons(grid,{"reset":"Сброс параметров","close":"Сохранить настройки и вернуться"})
	grid.reset_size()

func label(parent:Control,caption:String,width:int)->Label:
	var l:=Label.new()
	parent.add_child(l)
	l.text=caption
	l.custom_minimum_size.x=width
	l.modulate=Color("ffe5b4")
	return l

func adjust(amount:float,key:String,l:Label):
	l.text="  %.2f"%amount
	changed.emit(key,amount)

func buttons(parent:Control,list:Dictionary):
	var row:=HBoxContainer.new()
	parent.add_child(row)
	for key in list:
		var b:=Button.new()
		row.add_child(b)
		b.text=list[key]
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.custom_minimum_size.y=36
		b.pressed.connect(command.emit.bind(key))
