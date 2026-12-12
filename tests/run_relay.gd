extends SceneTree

const C := preload("res://scripts/config.gd")
const Nav := preload("res://scripts/nav.gd")
const Relay := preload("res://scripts/relay.gd")
const Shell := preload("res://scripts/shell.gd")
var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		printerr("[FAIL] ", msg)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var shell := Shell.new()
	root.add_child(shell)
	for data in shell.maps:
		var nav := Nav.new()
		check(nav.build(data).is_empty(), "map")
		var a := nav.links.front() as Vector2
		var b := nav.links.back() as Vector2
		check(nav.distance(a,b) / C.WALK < C.ECHO_TICKS * C.DT, data.name+" link walk")
		for first in [a,b]:
			var r := Relay.new(nav.links, [])
			check(not r.step(first, first), "single pad")
			check(r.step(a+b-first, first), "both pads")
			for tick in C.LINK_MUTE:
				r.step(first,a+b-first)
			check(r.mute == 0 and r.linked, "one burst only")
	var gates := Relay.new([], shell.maps.back().pulses)
	for i in gates.barriers.size():
		var zone := gates.barriers[i]
		var across := Vector2.RIGHT if zone.size.x == 1 else Vector2.DOWN
		var a := (zone.get_center()-across)*C.CELL
		var b := (zone.get_center()+across)*C.CELL
		gates.ticks = C.PULSE_PERIOD - gates.offsets[i] + C.PULSE_DANGER - 1
		check(gates.crossed(a,b) and gates.crossed(b,a), "red")
		gates.ticks += 1
		check(not gates.crossed(a,b), "green frame")
	shell.progress = Shell.Progress.new(true)
	shell.progress.select(C.STAGES)
	shell.play()
	var game := shell.game
	game.trigger_breach(game.player.position)
	check(game.alert.alarm and game.replay.sightings == 1, "pulse alarm")
	for guard in game.guards:
		check(guard.state.alarm_search, "guards converge")
	shell.open("home")
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Relay checks: ", "PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))
