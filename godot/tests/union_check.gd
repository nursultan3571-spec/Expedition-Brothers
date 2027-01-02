extends SceneTree
## No display required. All file operations use a disposable save slot.
const Model = preload("res://union/simulation.gd")
const R = preload("res://union/routes.gd")
var failed:=0
var count:=0
var game
func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	count+=1
	if not ok:
		push_error("FAIL: "+label)
		failed+=1

func route(m,edge:int,origin:int):
	m.d.node=origin
	m.d.flags["safe"+str(edge)]=true
	m.leave(edge)
	for i in 800:
		if m.d.mode!="road": break
		m.tick(.1)
	check(m.d.mode in ["town","fork"],"arrival "+str(edge))

func until_mode(mode:String):
	for i in 850:
		if game.d.mode!=mode:return
		game.sim.tick(.1)
	check(false,"stuck in "+mode)

func run():
	var m:=Model.new()
	check(m.atlas.nodes.size()==20 and m.atlas.edges.size()==32,"atlas size")
	m.tune.pace=1
	for i in 32:
		var e:Dictionary=m.atlas.edges[i]
		for start in [e.a,e.b]:
			m.start(1)
			m.d.intro=false
			var target:int=e.b if start==e.a else e.a
			route(m,i,start)
			check(m.d.node==target,"destination "+str(i))
			check(absf(m.d.hours-8-e.h)<0.01,"cost "+str(i))
			var n:Dictionary=m.atlas.nodes[target]
			check(m.pos().distance_to(Vector2(n.x,n.y))<0.01,"endpoint "+str(i))
	check(R.hours(m.atlas,9,0)<0 and R.hours(m.atlas,23,0)<0 and R.hours(m.atlas,26,3)<0,"closed roads")
	check(R.hours(m.atlas,10,3)+R.hours(m.atlas,29,3)+R.hours(m.atlas,0,3)==24,"winter")
	for steps in [[11,12,12,11],[11,12,10,29,0]]:
		m.start(1)
		m.d.node=0
		m.d.intro=false
		for edge in steps:
			m.d.fatigue=0.0
			route(m,edge,m.d.node)
		check(m.d.node==0 and absf(m.d.hours-8-(28 if steps.size()==4 else 36))<.01,"round trip")
	game=load("res://union/play.tscn").instantiate()
	game.save_path="user://test-union-"+str(OS.get_process_id())+".save"
	root.add_child(game)
	game.set_process(false)
	game.sim.tune=Model.TUNE.duplicate()
	game.act("pick1")
	for i in 99: game.sim.tick(.1)
	check(game.d.mode=="road","intro timing")
	for i in 3: game._process(.1)
	check(game.overlay=="arrival","approach")
	game.act("skip")
	game.sim.tune.pace=1
	for action in ["chief","contract","chart","letter","back","inn","hire","back","routes","go11"]:
		game.act(action)
	check(game.d.party.size()==2 and game.d.gold==11 and game.d.detailed and game.d.job,"town services")
	game.sim.tick(.2)
	var here:Vector2=game.sim.pos()
	game.act("turn")
	game.act("turn")
	game.act("side")
	game.act("pause")
	game.act("map")
	game._process(.2)
	game.act("back")
	check(game.overlay=="pause" and game.sim.pos()==here,"map + pause + turn")
	game.act("pause")
	for i in 27: game.sim.tick(.1)
	game.refresh()
	check(game.sim.context=="aid","optional battle")
	game.act("aid")
	while game.d.mode=="battle": game.sim.strike()
	check(game.d.skirmish=="saved","rescue")
	game.act("ride")
	game.sim.tick(.2)
	var escort_pos:Vector2=game.sim.pos()
	game.act("drop")
	check(not game.d.escort and game.sim.pos()==escort_pos,"dismount")
	until_mode("road")
	check(game.d.node==15,"Three ovens")
	game.act("routes")
	game.act("go12")
	for i in 30: game.sim.tick(.1)
	check(game.sim.context=="track","tracks reachable")
	game.act("track")
	until_mode("road")
	check(game.d.mode=="lair","detour")
	game.act("attack")
	while game.d.mode=="battle": game.sim.strike()
	check(game.d.flags.has("cleared"),"boss defeated")
	game.act("after")
	game.act("return")
	until_mode("road")
	check(game.d.mode=="junction" and game.d.detour==0,"physical return")
	game.act("east")
	until_mode("road")
	check(game.d.node==10 and game.d.flags.has("thanks"),"memory in Orena")
	game.act("deliver")
	var money:int=game.d.gold
	game.act("deliver")
	check(game.d.gold==money and not game.d.letter,"no double payment")
	check(game.save_game(),"save")
	game.d.gold=0
	check(game.restore() and game.d.gold==money and game.d.node==10,"restore")
	DirAccess.remove_absolute(game.save_path)
	for edge in [10,29,0]:
		game.act("go"+str(edge))
		until_mode("road")
	check(game.d.node==0 and game.d.mode=="town","unforced return across White Bridge")
	game.act("chief")
	game.act("collect")
	game.act("collect")
	check(game.d.gold==money+24 and not game.d.job,"single payment for clearing lair")
	game.debug_action("encounter")
	until_mode("road")
	check(game.d.skirmish=="escaped" and not game.d.flags.has("saved"),"ignore")
	game.debug_action("encounter")
	game.d.escort=true
	until_mode("road")
	check(game.d.mode=="battle","escort battle")
	game.debug_action("tracks")
	game.d.hours=359
	game.d.meal=8
	game.act("camp")
	game.act("sleep")
	check(game.d.food==6 and game.sim.season()==3 and game.d.meal==4,"season/sleep")
	game.debug_action("ambush")
	until_mode("road")
	check(game.d.mode=="battle" and game.d.foe=="ambush","ambush")
	game.debug_action("dam")
	check(game.d.flags.has("birds"),"dawn")
	game.ambient.stop()
	game.fx.stop()
	await create_timer(0.18).timeout
	game.queue_free()
	await process_frame
	await process_frame
	print("Union checks: ",count," / failures: ",failed)
	quit(1 if failed else 0)
