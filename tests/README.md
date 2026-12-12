# 纯逻辑测试

在工程根目录用 Godot 4.4 运行。无需插件，也不会启动游戏主场景。

```sh
godot --headless --path . --script res://tests/run_tests.gd
```

本机 PowerShell 若找不到 `godot`，可直接调用控制台版。

```powershell
Set-Location -LiteralPath 'D:\GameSoftware\sixseconds'
& 'D:\GameSoftware\software\godot-4.4\Godot_v4.4-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd
$LASTEXITCODE
```

## 新增一条测试

1. 在 `res://tests/test_cases.gd` 新增一个以 `test_` 开头的无参实例方法，返回类型为 `bool`。
2. 在方法内创建独立的测试对象。用返回值表达断言，只有 `true` 表示通过。需要检查多个步骤时，可在条件不满足时提前返回 `false`。
3. 重新运行上面的命令。入口会自动发现新方法，无需修改 `run_tests.gd`。

例如，检查守卫听到声音但转身后未看到玩家时是否恢复巡逻。

```gdscript
func test_guard_turn_without_sight() -> bool:
	var state := State.new()
	state.sense(false, true)
	for tick in C.TURN_TICKS:
		state.advance(false, false)
	return state.mode == State.PATROL
```

全部通过时退出码为 0。用例失败时打印 `[FAIL] 用例名`，继续执行剩余用例，最终退出码为 1。未发现任何用例时也会返回 1。

运行 `godot --headless --path . --script res://tests/run_scene.gd` 可额外验证主菜单、八关加载、黑屏及冻结情报。场景测试使用内存进度，不写玩家存档。
