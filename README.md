# 六秒延迟 · 独行

手电照到的是现在，平板显示的可能是几秒前。听脚步，观察守卫的转向，穿过八层大楼。单人潜行游戏，可离线游玩，进度保存在当前设备。

[直接试玩](https://cyranol.github.io/sixseconds/index.html) · [下载与版本记录](https://github.com/Cyranol/sixseconds/releases/latest)

| 设备 | 开始游戏 |
| --- | --- |
| Windows 64 位 | 下载 [SixSeconds.exe](https://github.com/Cyranol/sixseconds/releases/latest/download/SixSeconds.exe)，双击运行，无需安装 Godot。 |
| Android 7 及以上 | 下载 [Android 安装包](https://github.com/Cyranol/sixseconds/releases/latest/download/SixSeconds-Android-16K.apk)，打开文件安装。支持 ARM 手机和平板，ARM64 库已按 16 KB 对齐。 |
| Android 5 和 6 | 下载 [旧机兼容包](https://github.com/Cyranol/sixseconds/releases/latest/download/SixSeconds.apk)。两种 APK 选一个即可。 |
| iPhone、iPad | 用 Safari 打开[游戏](https://cyranol.github.io/sixseconds/index.html)，点“共享” → “添加到主屏幕” → “作为网页 App 打开” → “添加”。首次从主屏幕打开时保持联网，等游戏加载完成。可参照 [Apple 指南](https://support.apple.com/zh-cn/guide/iphone/iphea86e5236/27/ios/27)。 |

手机请横屏。网页版需要支持 WebGL 2 的浏览器。清理网站数据可能删除本地存档和离线缓存。浏览器、主屏幕 App 和独立安装包的进度不会自动同步。

## 第一次潜入

主角系着橙色围巾。进入黄色编号圆环激活检查点，走到绿色箭头通关。紫色菱形是可收集的档案。平板上方显示监控延迟，琥珀色轨迹记录巡逻方向。

| 动作 | 键鼠 | 触屏 |
| --- | --- | --- |
| 移动与照明 | WASD 或方向键移动，鼠标转动手电 | 左侧摇杆移动，在地图上拖动手电 |
| 奔跑与蹲伏 | 按住 Shift 跑，按住 Ctrl 蹲，网页用 C 蹲 | 点右侧按钮切换，再点恢复步行 |
| 监控与标记 | 按住 Tab，左键标记或取消 | 点“平板”开合，点图内位置标记或取消 |
| 诱饵与回声 | Q 放置诱饵，E 释放回声 | 点左侧对应按钮 |
| 暂停 | Esc | 点“暂停” |

诱饵会在六秒后响起。回声会重走你最近六秒的路线，需录满六秒且至少移动一格。让影子和自己同时站在两个青色三角上，能获得六秒无声脚步。守卫仍然能看见你。

独立的地狱挑战要求在 90 秒内带走档案并抵达出口。平板只能取得一次快照，被发现、闯红线或超时都会结束挑战。失败后可以回看最后六秒。

## 从源码运行

用 Godot 4.4 stable 标准版导入 `project.godot`，按 F5。无需服务器、账号或其他插件。

- `frontend/` 负责菜单、输入、物理场景、画面、回放展示和声音。
- `backend/` 在本机运行，负责巡逻和感知、警戒、体力、延迟、回声、机关、记录及存档。它不依赖前端。
- `data/` 包含八张地图。`config.gd` 提供共享常量，`main.tscn` 是启动场景。

导出时安装与 Godot 版本一致的导出模板。Windows、Web 和旧机兼容包使用 4.4 stable，Android 7 及以上安装包用 4.8 stable 从同一份源码导出。Android 发行构建需配置自己的签名密钥。Web 版请通过 HTTPS 或 localhost 提供服务，保留导出的相对路径。安装到主屏幕的 iOS 版本使用同一份 Web 构建。

如果自己部署 Web 版，首次打开时可让浏览器把引擎和游戏资源一起缓存。对 Godot 4.4 导出的 `index.service.worker.js` 做两处替换，部署到子目录时也能从目录首页进入已缓存的游戏。

| 原代码 | 发布版代码 |
| --- | --- |
| `cache.addAll(CACHED_FILES)` | `cache.addAll(FULL_CACHE)` |
| `cache.match(event.request)` | `cache.match(url === self.registration.scope ? CACHED_FILES[0] : event.request)` |

发布版使用 [Godot 引擎](https://godotengine.org/license/)。引擎和第三方声明随包提供，分别对应 [Godot 4.4](https://github.com/Cyranol/sixseconds/releases/latest/download/Godot-Notices.txt) 和 [Godot 4.8](https://github.com/Cyranol/sixseconds/releases/latest/download/Godot-Notices-Android-16K.txt)。
