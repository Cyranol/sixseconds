extends SceneTree

# 真实物理帧走完第八层，不改玩家位置、视野、听觉或存档。目标格用地图原索引。
const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
# 主线和地狱纪录均使用内存替身，挑战内部仍然走原本的练习存档。
class MemoryProgress extends "res://scripts/progress.gd":
	var writes := 0

	func save() -> void:
		writes += 1

	func record_hell(ticks: int) -> bool:
		hell_ticks = ticks
		return true

const ROUTE := [
	["left",2], ["up",22], ["up",15,"crouch"], ["right",7,"crouch"],
	["right",8], ["up",6], ["wait",16.5], ["right",12], ["up",2],
	["right",25], ["left",23], ["wait",25], ["down",9], ["left",21], ["down",12],
	["left",17], ["left",14,"crouch"], ["up",9,"crouch"], ["echo"], ["wait",35.35],
	["right",19], ["down",13], ["wait",38.6], ["down",17], ["right",26],
	["down",20], ["right",28], ["wait",47.5], ["down",23], ["right",29],
	["right",34,"run"], ["up",16,"run"], ["right",35,"crouch"], ["up",14],
	["up",13,"crouch"], ["left",32,"crouch"], ["up",6,"crouch"],
	["up",4], ["right",36], ["up",3]
]
var shell := Shell.new()

func _initialize() -> void:
	run.call_deferred()

func drive(cmd: Array) -> bool:
	var action: String = cmd[0]
	if action == "echo":
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		shell._input(key)
		return true
	if action == "wait":
		if shell.game.replay.ticks >= roundi(cmd[1] * C.HZ):
			return true
	else:
		var axis := Vector2.AXIS_X if action in ["left","right"] else Vector2.AXIS_Y
		var target: float = cmd[1] * C.CELL + C.CENTER[axis]
		var direction := 1 if action in ["right","down"] else -1
		if direction * (target - shell.game.player.position[axis]) <= C.CELL * .01:
			return true
	for k in ["up","down","left","right","run","crouch"]:
		if k in cmd:
			Input.action_press(k)
		else:
			Input.action_release(k)
	return false

func run() -> void:
	root.add_child(shell)
	var save := MemoryProgress.new(true)
	save.practice = false
	shell.progress = save
	shell.open("home")
	for action in ["hell", "strike"]:
		shell.focus = shell.panel.actions.find(action)
		if shell.focus < 0:
			printerr("[FAIL] missing action ", action)
			quit(1)
			return
		shell.choose()
	var step := 0
	var game := shell.game
	var first := false
	var acquired := false
	var second := false
	await physics_frame
	for tick in C.HELL_SECONDS * C.HZ + 1:
		if game.checkpoint == 1 and not game.carrying:
			first = true
		if first and game.carrying and game.checkpoint == 1:
			acquired = true
		if acquired and game.checkpoint == C.CHECKPOINTS:
			second = true
		if shell.page != "":
			break
		while step < ROUTE.size() and drive(ROUTE[step]):
			step += 1
		if step == ROUTE.size():
			break
		await physics_frame
	var ok := shell.page == "win" and second and game.carrying and game.synced and game.replay.sightings == 0
	ok = ok and save.hell_ticks == game.replay.ticks and save.writes == 0
	print("Hell route: %s at %.2fs, step %d, page %s" % ["PASS" if ok else "FAIL", float(game.replay.ticks) / C.HZ, step, shell.page])
	if not ok:
		printerr("[FAIL] ", shell.failure, " cp1=", first, " archive=", acquired, " cp2=", second,
			" sync=", game.synced, " sightings=", game.replay.sightings, " writes=", save.writes)
	shell.queue_free()
	# 固定帧率加速运行时，Dummy 音频线程仍按实际时间释放结算提示音。
	var end := Time.get_ticks_msec() + C.MS_PER_SECOND / 2
	while Time.get_ticks_msec() < end:
		OS.delay_msec(C.MS_PER_SECOND / C.HZ)
		await process_frame
	quit(0 if ok else 1)
