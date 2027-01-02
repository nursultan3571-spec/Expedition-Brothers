extends SceneTree
## Run with a display. Pass an existing output folder after --.
var game
var out:String
func _initialize():
	go.call_deferred()

func snap(tag:String):
	game.present()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+tag+".png")
	print("Rendered ",tag)

func go():
	out=OS.get_cmdline_user_args()[0]
	root.size=Vector2i(1280,720)
	game=load("res://union/play.tscn").instantiate()
	game.save_path="user://union-test-screens.save"
	root.add_child(game)
	game.set_process(false)
	await snap("title")
	game.act("pick0")
	await snap("road")
	game.debug_action("arrival")
	game.flight=3.2
	await snap("approach")
	game.flight=5.9
	await snap("gate")
	game.act("skip")
	await snap("town")
	game.act("chief")
	game.act("chart")
	game.act("contract")
	game.act("back")
	game.act("map")
	await snap("map")
	game.act("back")
	game.act("routes")
	await snap("routes")
	game.debug_action("encounter")
	game.d.p=.42
	game.sim.tick(.12)
	game.refresh()
	await snap("caravan")
	game.act("aid")
	await snap("battle")
	game.debug_action("tracks")
	await snap("tracks")
	game.act("side")
	await snap("side")
	game.act("camp")
	await snap("camp")
	game.tuning.open(game.sim.tune)
	await snap("tune")
	game.debug_action("dam")
	await snap("dam")
	game.ambient.stop()
	game.fx.stop()
	await create_timer(0.18).timeout
	game.queue_free()
	await process_frame
	await process_frame
	quit()
