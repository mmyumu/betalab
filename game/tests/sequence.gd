extends "res://tests/mission.gd"

func exercise() -> void:
	await wait_steps(8)
	var r = game.reception
	var a = game.prep.analysis
	var menu = game.options
	r.orders[0].gross = 988
	game.lims.open(r.monitor)
	await wait_steps(50)
	var display = game.lims.active
	display.click(Vector2(985,467))
	verify(r.orders[0].confirmed_net==562,"Confirm gross to net via LIMS")
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-gross")
	a.lc.method.repeats = 3
	a.click(a.bench.run_key,game.aim_position())
	display.select_tab(2)
	display.click(Vector2(246,611))
	await wait_steps(5)
	verify(not a.sample.running and a.sample.result.runs.size()==3,"Fast forward preserves all injections")
	terminal_key(KEY_ESCAPE)
	await wait_steps(38)
	menu.open_journal()
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-series")
	menu.exports.get_child(1).pressed.emit()
	verify(menu.destination.visible,"ZIP save dialog")
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-save")
	menu.destination.hide()
	a.lc.open()
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-injections")
	menu.close()
	quit(1 if failures else 0)
