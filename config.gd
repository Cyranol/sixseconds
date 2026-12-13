extends RefCounted

const MAP := "res://data/map_%02d.json"
const SAVE := "user://progress.json"
const SAVE_TEMP := SAVE + ".tmp"
const SAVE_DAMAGED := SAVE + ".bak"
const FIRST_STAGE := 1
const STAGES := 8
const CHECKPOINTS := 2
const CELL := 32.0
const CENTER := Vector2.ONE * CELL / 2
const HZ := 60
const DT := 1.0 / HZ
const WALL_LAYER := 1
const RADIUS := 11.0
const WALK := 90.0
const RUN := 200.0
const CROUCH := 45.0
const FLOOR_SPEED := {"boost": 1.5, "brake": 0.6}
const STAMINA_MAX := 3.0
const STAMINA_REGEN := 0.5
const STAMINA_RESTART := STAMINA_MAX * 0.3
const CROUCH_REGEN := 1.5
const STAMINA_BAR := Vector2(180, 5)
const STAMINA_HIGH := 0.6
const STAMINA_LOW := 0.3
const STAMINA_BLINK_TICKS := roundi(0.5 * HZ)
const STAMINA_MIN_ALPHA := 0.35
const STAMINA_GLOW := 2
const SOUND := {CROUCH: 1.5 * CELL, WALK: 4 * CELL, RUN: 9 * CELL}
const STEP_TICKS := roundi(0.45 * HZ)
const DECOY_TICKS := 6 * HZ
const DECOY_STEPS := 3
const DECOY_HUD := Rect2(1028, 32, 234, 28)
const DECOY_RING := CELL * 0.72
const ECHO_TICKS := 6 * HZ
const ECHO_DISTANCE := CELL
const ECHO_HUD := Rect2(DECOY_HUD.position + Vector2.DOWN * DECOY_HUD.size.y, DECOY_HUD.size)
const ECHO_INK := Color("50d5ff")
const ECHO_TRAIL := [0.72, 0.27, 0.13]
const ECHO_SKIP := HZ / 10
const ECHO_PREVIEW := 2 * HZ
const ECHO_SOURCE_ALPHA := 0.63
const ECHO_WAVE := CELL * 2
const ECHO_SCAN := HZ / 4
const ECHO_STRIPS := 3
const ECHO_SHEAR := 0.35
const NOISE_ALPHA := {CROUCH: 0.12, WALK: 0.28, RUN: 0.5}
const NOISE_WIDTH := 2.0
const NOISE_SEGMENTS := 128
const NOISE_PULSE := 1.15
const NOISE_SECONDS := 0.45
const NOISE_DASHES := 48
const LIGHT_ANGLE := deg_to_rad(60.0)
const LIGHT_RANGE := 8 * CELL
const CROUCH_LIGHT_ALPHA := 0.75
const LIGHT_TRANSITION := 0.18
const CROUCH_SCALE := 0.72
const CROUCH_TRANSITION := 0.15
const CROUCH_DASHES := 8
const DASH_FRACTION := 0.5
const DASH_STEPS := 3
const TRAIL_INTERVAL := 0.06
const TRAIL_ALPHA := [0.35, 0.2, 0.1]
const TRAIL_INTERVAL_TICKS := TRAIL_INTERVAL * HZ
const PLAYER_Z := 1
enum { OCCLUSION_ONLY, FLASHLIGHT }
const VISION_MODE := 1 # 0 仅遮挡，1 手电锥
const NEAR_VISION := 2 * CELL
const VIEW_ANGLE := deg_to_rad(70.0)
const VIEW_RANGE := 8 * CELL
const HEARING := 6 * CELL
const DOG_HEARING_MULTIPLIER := 2.0
const TURN_TICKS := roundi(0.6 * HZ)
const CHASE := 235.0
const CHASE_MAX := 20.0
const CHASE_MAX_TICKS := roundi(CHASE_MAX * HZ)
const BLIND_TICKS := 4 * HZ
const CHASE_DISTANCE := 18 * CELL
const ALERT_TICKS := 30 * HZ
const ALERT_VIEW := 1.15
const ALERT_SPEED := 1.10
const SEARCH_TICKS := 6 * HZ
const SWEEP_ANGLE := deg_to_rad(60.0)
const SENTRY_FACING := 90.0
const SENTRY_SWEEP := 18.0
const SENTRY_SWING := 60.0
const SENTRY_LEAVE_SPEED := 1.6 * CELL
const SENTRY_RETURN_SPEED := 1.28 * CELL
const SENTRY_SNAP := 0.5 * CELL
const SENTRY_OPEN_SIDES := 3
const FLASH_ALPHA := 0.25
const FLASH_SECONDS := 0.3
const LOST_TICKS := 2 * HZ
const ARREST_TICKS := roundi(1.2 * HZ)
const CONTACT := 2 * RADIUS
const SAMPLE_HZ := 10
const TABLET_TRAIL_SECONDS := 3
const SAMPLE_TICKS := HZ / SAMPLE_HZ
const SIGHT_TICKS := roundi(0.1 * HZ)
const CAPACITY := 12 * SAMPLE_HZ
const MS_PER_SECOND := 1000
const SAMPLE_MS := MS_PER_SECOND / SAMPLE_HZ
const DELAYS_MS := [0, 3000, 6000, 9000, 12000]
const MAX_MARKS := 3
const PIN_NAMES := "ABC"
const PIN_INK := Color("88caff")
const PIN_HIT := 14.0
const PIN_OFFSET := 27.0
const PIN_RADIUS := 5.0
const PIN_TYPE := 16.0
const PIN_BADGE := [Vector2(-12,-12), Vector2(8,-12), Vector2(12,-8), Vector2(12,12),
	Vector2(-8,12), Vector2(-12,8)]
const PIN_WORLD_ALPHA := 0.83
const PIN_BAR_HEIGHT := 42.0
const PIN_COUNT_WIDTH := 136.0
const PIN_ACTION_WIDTH := 186.0
const PIN_CLEAR_SECONDS := 1.0

const AUDIO_RATE := 22050
const SAMPLE_BYTES := 2
const PCM_PEAK := 32767
const AUDIO_SEED := 6044
const CLICK_FADE := 0.002
const NOISE_FILTER := 0.32
const FADE_SAMPLES := CLICK_FADE * AUDIO_RATE
const STEP_KEYS := ["crouch", "walk", "run", "boot", "rush", "paw"]
const GRAIN_FILTER := .27
const SOLE_FILTER := .057
const SOLE_TONE := .28
const SOLE_GRAIN := 3.1
const STEP_GAIN := .84
# 每次落地改变鞋底触地、跟部回弹的时间和强度，不改变脚步事件帧。
const STEP_TAKES := [[1.0, 1.0, 1.0], [.95, 1.18, .79], [1.04, .86, .91], [.98, 1.06, 1.12]]
const STEP_ORDER := [0, 1, 2, 3, 1, 0, 3, 2]
# 各层地面回响。依次为配电钢板、木板、车库水泥、餐厅砖面、机柜地板、瓷砖、屋面与晶面。
const FLOOR_TAIL := [
	[.012,.17,648,624,.034,.045,22], [.017,.12,221,160,.078,.108,31],
	[.024,.16,168,93,.028,.12,19], [.014,.12,478,427,.042,.102,33],
	[.019,.19,337,294,.063,.052,23], [.016,.14,858,787,.032,.10,30],
	[.021,.17,122,71,.025,.16,19], [.028,.2,1173,1163,.027,.047,17]
]
const FLOOR_SOFTNESS := .27
const CHASE_STEP := roundi(0.25 * HZ)
const PAW_STEP := roundi(0.31 * HZ)
const PAW_CHASE := roundi(0.18 * HZ)
const MASTER_VOICES := 3
# 叠加短音层。各列依次为起点秒、长度秒、起止频率、音调增益、噪声增益、衰减率。
const VOICES := {
	"echo": [[0, .16, 175, 60, .21, .17, 26], [.037, .1, 420, 220, .065, .13, 34],
		[.08, .19, 785, 915, .047, .03, 16]],
	"echo_start": [[0, .18, 440, 880, .076, .03, 14], [.062, .22, 660, 1320, .073, .02, 13]],
	"archive": [[0, .107, 244, 175, .058, .19, 20], [.052, .14, 659, 659, .108, .015, 16],
		[.156, .33, 988, 988, .074, 0, 10]],
	"sync": [[0, .198, 294, 294, .107, .035, 10], [0, .215, 440, 440, .068, .025, 9],
		[.137, .51, 587, 587, .098, .024, 7], [.137, .51, 881, 880, .052, 0, 7]],
	"nav": [[0, .038, 1174, 870, .047, .016, 84], [.012, .036, 1760, 1740, .016, 0, 75]],
	"accept": [[0, .09, 586, 587, .067, .009, 34], [.039, .14, 880, 880, .047, 0, 27]],
	"crouch": [[0, .104, 126, 65, .029, .06, 32], [.027, .1, 212, 99, .009, .069, 25]],
	"walk": [[0, .14, 136, 70, .135, .112, 29], [.013, .066, 362, 208, .036, .127, 42],
		[.057, .105, 119, 61, .066, .102, 31]],
	"run": [[0, .16, 161, 62, .222, .193, 24], [.012, .072, 406, 190, .056, .21, 39],
		[.042, .11, 121, 71, .10, .152, 28]],
	"boot": [[0, .19, 102, 48, .276, .193, 18], [.009, .082, 443, 239, .1, .256, 36],
		[.074, .12, 162, 74, .143, .164, 29]],
	"rush": [[0, .17, 126, 52, .309, .241, 21], [.008, .094, 546, 345, .118, .249, 34],
		[.049, .12, 179, 87, .136, .187, 28]],
	"paw": [[0, .06, 1340, 720, .124, .18, 76], [.019, .058, 950, 650, .135, .14, 60],
		[.045, .094, 225, 98, .16, .1, 39]],
	"radio": [[0, .154, 810, 799, .018, .28, 10], [.058, .095, 1120, 1090, .07, .078, 25],
		[.18, .08, 686, 674, .032, .16, 33]],
	"sniff": [[0, .103, 230, 270, .021, .21, 8], [.019, .08, 389, 372, .015, .202, 18],
		[.15, .129, 240, 325, .022, .26, 13], [.182, .095, 389, 358, .031, .22, 18]],
	"chase": [[0, .32, 116, 51, .217, .14, 12], [0, .16, 370, 413, .125, .084, 11],
		[.11, .32, 740, 760, .128, .032, 12], [.11, .38, 369, 369, .108, .064, 10]],
	"alarm": [[0, .34, 554, 588, .092, .092, 6], [0, .37, 277, 294, .091, .02, 6],
		[.31, .44, 740, 746, .101, .094, 6], [.31, .44, 369, 373, .108, .044, 6]],
	"caught": [[0, .65, 115, 36, .22, .095, 5], [.015, .24, 232, 58, .121, .29, 23],
		[.072, .38, 294, 146, .07, .06, 8], [.172, .58, 147, 73, .083, .06, 6]],
	"power_off": [[0, .09, 390, 65, .18, .25, 25], [.035, .55, 278, 42, .138, .03, 4]],
	"power_on": [[0, .22, 115, 394, .132, .044, 8], [.12, .22, 588, 588, .08, 0, 14]],
	"save": [[0, .09, 325, 161, .061, .142, 29], [.023, .29, 587, 587, .124, 0, 9],
		[.108, .39, 880, 880, .087, 0, 8], [.245, .28, 1175, 1175, .028, 0, 11]],
	"open": [[0, .058, 344, 194, .061, .109, 45], [.012, .09, 880, 899, .046, .021, 26],
		[.058, .12, 1175, 1175, .025, 0, 24]],
	"close": [[0, .076, 660, 641, .044, .024, 28], [.027, .055, 263, 173, .063, .093, 45]],
	"pin": [[0, .052, 1047, 1056, .054, .045, 41], [.034, .11, 1568, 1568, .047, 0, 31]],
	"unpin": [[0, .061, 1047, 784, .05, .033, 36], [.034, .085, 523, 516, .055, .02, 32]],
	"arm": [[0, .085, 1080, 980, .088, .08, 35], [.064, .12, 540, 490, .093, .05, 27]]
}
const PAN := 2.0
const EAR_RANGE := 18 * CELL

# 配乐《余波》。80 BPM 的两个 4/4 小节恰好六秒，每格为十六分音符。
const MUSIC := 35
const SONG_STEP := 0.1875
const SONG_PHRASE := 32
const SONG_RATE := 16000
const SONG_BUDGET_US := 1400
const SONG_BLOCK := 64
const SONG_FADE := 6.0
const SONG_DUCK := .28
const SONG_SILENT := .0001
const NAV_INTERVAL_MS := 70
const AUDIO_DRAIN := 0.2
const D5 := 587.329536
const BELL_DURATION := 1.15
const PAD_DURATION := 1.40
const BASS_DURATION := .19
const BELL_ATTACK := .004
const BELL_DECAY := 3.4
const BELL_INDEX := 1.08
const BELL_RATIO := 3.005
const BELL_SHINE := .32
const BELL_BLOOM := 24.0
const PAD_ATTACK := .22
const PAD_DETUNE := .0063
const PAD_OVERTONE := .24
const PAD_AIR := .14
const BASS_ATTACK := .008
const BASS_DECAY := 17.0
const BASS_EDGE := .41
const NOTE_RELEASE := .048
const OCTAVE := 12.0
const SONG_HEADROOM := .48
const BELL_DETUNE := .0016
const ECHO_DETUNE := .997
const PAD_SLOW := .44
const PAD_TAPE := .08
# Dm9 / Bbmaj9 / Fmaj9 / Cadd9。各行分别是低音、长音堆叠和六音动机，相对 D。
const SONG_CHANGES := [
	[0, [0, 7, 14, 15], [7, 12, 14, 15, 10, 7]],
	[-4, [-4, 3, 10, 12], [3, 7, 10, 12, 7, 3]],
	[3, [3, 7, 12, 14], [7, 12, 14, 19, 15, 14]],
	[-2, [-2, 5, 10, 12], [10, 5, 2, 5, 10, 12]]
]
const PAD_ONSETS := [0, 1, 2, 3, 16, 17, 18, 19]
const BELL_ONSETS := [0, 5, 8, 12, 19, 24]
const BELL_VELOCITY := [.52, .38, .45, .51, .40, .32]
const BELL_ECHO := 3
const BELL_RETURN := .31
const PAD_GAIN := .21
const BASS_PATTERN := {0: .56, 3: .23, 6: .43, 10: .32, 14: .24}
const BASS_UP := [3, 14]
const KICK_PATTERN := {0: .61, 6: .48, 8: .45, 12: .54, 15: .19}
const BRUSH_PATTERN := {2: .34, 5: .16, 10: .4, 13: .12, 14: .29}
const BRUSH_LOW := .87
const THUMP_DURATION := .24
const THUMP_ATTACK := .002
const THUMP_DECAY := 15.0
const THUMP_BODY := 50.0
const THUMP_PITCH := 1.7
const THUMP_FALL := 72.0
const BRUSH_DURATION := .105
const BRUSH_DECAY := 52.0
const BRUSH_METAL := 3540.0
const BRUSH_EDGE := .22
const BRUSH_SPREAD := .56
const BASS_GRIT := .2
const BASS_METER := 16
const CODA := [0, 7, 12, 14, 19, 24]
const CODA_GAIN := .38
const CADENCE_GAP := .10
const CODA_PAD := [0, 7, 14]
# 追逐时加入短弓。八分音符的重音按 3+3+2 分组，二次警报补入高八度答句。
const BOW_DURATION := .37
const BOW_ATTACK := .026
const BOW_DECAY := 7.8
const BOW_DRIFT := .006
const BOW_VIBRATO := .21
const BOW_SWELL := {4: 7, 20: 14}
const SWELL_GAIN := .24
const BOW_PARTIALS := [.73, .45, .32, .21, .18, .13, .095, .083, .048, .041]
const BOW_ROSIN := .105
const BOW_PHRASE := [0, 7, 12, 0, 7, 14, 12, 7, 0, 7, 12, 0, 14, 7, 12, 14]
const BOW_LEVELS := [.84, .48, .57, .78, .48, .57, .74, .53]
const HIGH_REPLY := {3: .46, 7: .35, 9: .42, 13: .5, 15: .41}
const RESTORE_FADE := 1.65
const ALERT_TAIL := 8 * HZ
const ROOM_KEYS := [0, -5, -2, 3, -2, 0, 3, -5]
# 空气垫、玻璃琴、切分低音、鼓组、终止式、短弓。
const SONG_MIX := {
	"title": [.79, .70, .36, .19, 0.0, 0.0],
	"stealth": [.46, .23, .16, 0.0, 0.0, 0.0],
	"blackout": [.22, 0.0, .27, 0.0, 0.0, 0.0],
	"alert": [.48, .11, .62, .28, 0.0, .12],
	"alarm": [.43, .05, .65, .46, 0.0, .44],
	"chase": [.47, .04, .81, .79, 0.0, .72],
	"pursuit": [.46, 0.0, .86, .91, 0.0, .86],
	"pause": [.20, .035, 0.0, 0.0, 0.0, 0.0],
	"caught": [.14, .0, 0.0, 0.0, 0.0, 0.0],
	"result": [.4, .0, .0, .0, 1.0, 0.0]
}

const TABLET_SCALE := 0.5
const TABLET_MARGIN := CELL
const FRAME := 10.0
const THIN := 1.0
const EDGE := 3.0
const BEVEL := 5.0
const SEGMENTS := 40
const RAYS := 80
const POINTER := 1.95
const RING := 1.43
const DOT_SCALE := 1.45
const ARREST_START := 4.0
# 每层独有的环境色与导视色。角色、风险、存档和出口使用独立的功能色。
enum Room { POWER = 1, ARCHIVE, GARAGE, CANTEEN, SERVER, SURGERY, ROOF, CLOCK }
const ROOMS := {
	Room.POWER: {"floor": Color("203f55"), "light": Color("4384a0"), "wall": Color("65899e"), "accent": Color("ffca62"), "trim": Color("6be9ed")},
	Room.ARCHIVE: {"floor": Color("513a39"), "light": Color("b6764c"), "wall": Color("b17a50"), "accent": Color("ffcf8b"), "trim": Color("91d5b1")},
	Room.GARAGE: {"floor": Color("34445a"), "light": Color("68849b"), "wall": Color("8195aa"), "accent": Color("ffab67"), "trim": Color("a1d9ff")},
	Room.CANTEEN: {"floor": Color("674749"), "light": Color("cf8b70"), "wall": Color("d29970"), "accent": Color("ffa793"), "trim": Color("a4edd5")},
	Room.SERVER: {"floor": Color("1f315b"), "light": Color("425fc9"), "wall": Color("536eab"), "accent": Color("79c8ff"), "trim": Color("aa9bff")},
	Room.SURGERY: {"floor": Color("27545e"), "light": Color("5da49e"), "wall": Color("a4d3cc"), "accent": Color("83f5db"), "trim": Color("e1ffff")},
	Room.ROOF: {"floor": Color("394061"), "light": Color("9e7ab0"), "wall": Color("898ebb"), "accent": Color("d4b7ff"), "trim": Color("ffcc92")},
	Room.CLOCK: {"floor": Color("332b56"), "light": Color("8454a4"), "wall": Color("836db2"), "accent": Color("ff9eda"), "trim": Color("89e4ff")}
}
const ROOM_HUD := 0.32
const ROOM_FOCUS := 0.21
const ROOM_GLOW := 0.54
const ROOM_WASH := 0.12
const ROOM_RIM := 0.19
const ROOM_SHADE := 0.24
const ROOM_TILE := 0.063
const ROOM_BAND := 0.36
const ROOM_WINDOW := 24.0
const ROOM_SUN := Color("ffdcac28")
const ROOM_CABINET := Color("e2efe8")
const ROOM_PLATE := Color("e9f4f5")
const ROOM_TABLE := Color("deb188")
const ROOM_TRAY := Color("835041")
const ROOM_LEAF := Color("54a680")
const ROOM_SERVICE := Color("674234")
const ROOM_SHELF := Color("483738")
const ROOM_TEAL := Color("449e9b")
const ROOM_TINT := Color("e3f7ff24")
const ROOM_RACK := Color("6385b4")
const ROOM_DISK := Color("9fc8f2")
const VISION_EDGE := Color("ffffff71")
const VISION_WIDTH := 1.65
const GATE_BASE := Color("0d293adc")
const ROOM_COUNTER := 2.5 * CELL
const RACK_STEP := 9.0
const ROOM_GRID := 0.10
const ROOM_SIDE := 0.56
const ROOM_SHINE := 0.42
const ROOM_TRIM := 0.60
const ROOM_BADGE := 22.0
const ROOM_LIST_BADGE := 30.0
const ROOM_PREVIEW_BADGE := 42.0
const ROOM_LIST_X := 99.0
const ROOM_PREVIEW_INSET := Vector2(55, 45)
const PANEL_PITCH := 3 * CELL
const PANEL_INSET := 5.0
const RECESS := 0.64
const PAINT := Color("fff3c8")
const GLASS := Color("19354c")
const BINDERS := [Color("f0bf80"),Color("579693"),Color("d9855f"),Color("e4d6ae"),Color("847475")]
const CARS := [Color("76b4da"),Color("efae54"),Color("e4e5d8"),Color("55b6b8")]
const VEHICLE_GRID := Vector2(100,50)
const FAN_BLADES := 7
const FAN_HUB := 0.2
const CLOCK_STEPS := 60
const CLOCK_MAJOR := 5
const CLOCK_RADIUS := 11 * CELL
const CLOCK_ARMS := [Vector2(0.62,-0.38),Vector2(-0.24,-0.91)]
const BAY_WIDTH := 3 * CELL
const BAY_LENGTH := 5 * CELL
const BAY_GUTTER := CELL * 2
const CABINET_STEP := 40.0
const BOOK_STEP := 12.0
const CIRCUIT_STEP := 5 * CELL
const FOLDER_TAB := 6.0
const PLATE_RADIUS := 14.0
const MEDICAL_GREEN := Color("46a99f")
const SERVER_LED := Color("64f2ff")
const VANE_COLOR := Color("8ba8c6")
const RACK_BARS := 5
const DIAL_GLOW := Color("e1bcff38")
const COIL := Color("deb26a")
const SHADE := Color("070e16b0")
const WALL_TOP := Color("708d98")
const METAL := Color("425e6a")
const DECK_PITCH := 2 * CELL
const DECK_STEEL := Color("75b6c309")
const DECK_BOLT := Color("7898aa32")
const DECK_SHADOW := Color("01081038")
const DECK_STAMP := Color("6ea1b21c")
const DECK_SLOPE := Vector2(0.38, 1)
const DECK_LIGHT := Color("ff9854")
const LIGHT_PITCH := 6
const SIDE_LIGHTS := 3
const SHADOW_LAYERS := 3
const LIGHT_POOL := CELL * 2.75
const LIGHT_SPILL := 0.21
const STRIP_LENGTH := 0.78 * CELL
const WINDOW_BANDS := 4
const WINDOW_GAP := 17.0
const VENT_PITCH := 6
const VENT_SLOTS := 3
const VENT_LENGTH := 8
const PANEL := Color("102c39")
const SCAN_GRID := Color("26728162")
const PLAN_WALL := Color("476e80")
const PLAN_LINE := Color("8bbac1")
const FRAME_INK := Color("061018")
const FLOOR_GLOW := Color("26526172")
const LAMP_WASH := 0.28
const LAMP_RANGE := 2.0 * CELL
const ACTOR_GLOW := 4.0
const FIGURE_RING := 20.0
const FIGURE_RIM := 0.65
const FIGURE_PEN := 1.55
const FIGURE_SHADOW := Color("010711a6")
const FIGURE_STRIDE := CELL * 1.35
const FIGURE_SWING := 3.0
const FIGURE_FLIP := 0.05
const FIGURE_BADGE := 0.79
const FIGURE_BADGE_GAP := 0.75 * CELL
const DOG_COAT := Color("8755ac")
const DOG_CHEST := Color("fff3db")
const VISOR := Color("081522")
const HOOD := Color("339e98")
const UNIFORM := Color("8e3e47")
const PAD_TICKS := 4
const BRACKET_SIZE := 0.34 * CELL
const SCREEN_RIM := 54.0
const CYAN := Color("6ee6ea")
const PLAYER := Color("96ffdf")
const BEAM := Color("c7fff2a1")
const ENEMY := Color("ff7257")
const ALERT := Color("ff665571")
const ALERT_CONE := Color("ff3030ad")
const ALERT_CONE_HISTORY := Color("bf2424ad") # 亮红色 RGB 的 75%，透明度不变
const FEED := Color("ffad61")
const FEED_CONE := Color("ffb55392")
const FALLOFF := 0.22
const MARK := Color("fff2a2")

const REPLAY_FRAMES := 60 * SAMPLE_HZ
const PREDICTION_TICKS := 3 * HZ
const PREDICTION_MOVE := CELL
const JUDGMENT_WEIGHT := 0.50
const STEALTH_WEIGHT := 0.30
const TIME_WEIGHT := 0.20
const DETECTION_PENALTY := 0.5
const TARGET_TIME_FACTOR := 1.5
const RESULT_SCORE := Vector2(84, 490)
const NO_GUARD := -1
const PLAYER_TRACK := Color("ffdc56")
const GUARD_TRACK := Color("ff595f")
const PAPER := Color("eef6fa")
const MUTED := Color("adc3d1")
const MAP_ORIGIN := Vector2(56, 158)
const MAP_HEIGHT := 420.0
const MAP_RIGHT := Vector2(664, 158)
const TRACE_WIDTH := 6.0
const TRACE_ALPHA := 0.65
const TITLE_POS := Vector2(54, 36)
const TITLE_SIZE := 54.0
const LABEL_SIZE := 29.0
const SUMMARY_Y := 746.0
const SUMMARY_SIZE := 32.0
const RESTART_Y := 863.0
const KEY_BOX := Vector2(334, 66)
const PLAY_SECONDS := 6.0
const PLAY_RATE := 0.5
const SEEK_SECONDS := 0.5
const SCRUB := Rect2(56, 661, 1168, 8)
const MAP_LABEL_Y := 111.0
const EVENT_Y := 607.0
const CLOCK_Y := 698.0
const PLAY_KEYS := Vector2(56, 850)
const VERDICT_SCORE := Vector2(1224, 62)
const REPLAY_PIN := 26.0
const REPLAY_PEN := 4.0
const LAST_VIEW := Vector2(840, 698)
const GLYPH_GRID := 16.0
const GLYPH_TILE := 64
const GLYPH_SIZE := 48.0
const GLYPH_COLUMNS := 20
const GLYPH_GAP := 2.0
const LATIN_ADVANCE := 11.0
const PEN := 1.12
const ASCII_MAX := 127

const PAD_RADIUS := CELL * 0.7
const ARCHIVE_INK := Color("afa2ff")
const ARCHIVE_RADIUS := CELL * 0.46
const ARCHIVE_HUD := Vector2(1074, 932)
const ARCHIVE_TOTAL := Vector2(904, 714)
const PAD_INK := Color("ffd36b")
const EXIT_INK := Color("73ffc2")
const DOG_INK := Color("e5a5ff")
const DOG_RING_ALPHA := 0.36
const DOG_RING_WIDTH := 2.0
const DOG_TICKS := 4
const DOG_TICK_LENGTH := 14.0
const GLARE_FILL := Color("ffe69a52")
const GLARE_EDGE := Color("ffebadf0")
const GLARE_RAYS := 8
const GLARE_ICON := Color("ffe69a7a")
const BAR_TYPE := 22.0
const STAGE_PAD := 206.0
const CLOCK_PAD := 222.0
# 保留原底栏各项的占位，独立于体力条宽度。
const LEGEND_PAD := 576.0
const EXIT_PAD := 334.0
const EXIT_ARROW := 0.56
const HOTKEY_PAD := 644.0
const STATUS_GAP := 24.0
const HUD_PANEL := Color("091822ee")
const KEYCAP := Color("233947")
const GAIT_PIPS := {CROUCH: 1, WALK: 2, RUN: 3}
const GAIT_BAR_WIDTH := 3.0
const GAIT_BAR_STEP := 6.0
const PROGRESS_GAP := 4.0
const BAR_EDGE := 12.0
const HUD_PAUSE_PAD := 190.0

const SETTINGS := "user://settings.json"
const OPTION_ROWS := ["volume", "music", "opacity", "assist", "vision_mode", "bind", "back"]
const SLIDERS := ["volume", "music", "opacity"]
const PERCENT := 100
const VOLUME := 80
const OPACITY := 90
const MIN_OPACITY := 20
const SLIDER_STEP := 5
const SECONDS_PER_MINUTE := 60
const RANKS := {90: "rank.s", 75: "rank.a", 60: "rank.b", 0: "rank.c"}
const MASTER_BUS := 0
const DEADZONE := 0.24
const NAV_THRESHOLD := 0.65
const CURSOR_SPEED := 22 * CELL
const CURSOR_SIZE := 26.0
const ASSIST_BADGE := Vector2(138, 38)
const KEYBOARD := 0
const PAD := 1
const TOUCH := 2
const WEB_CROUCH_KEYS := [KEY_C, KEY_Z, KEY_X]
const BINDINGS := {
	"up": [KEY_W, JOY_BUTTON_DPAD_UP],
	"down": [KEY_S, JOY_BUTTON_DPAD_DOWN],
	"left": [KEY_A, JOY_BUTTON_DPAD_LEFT],
	"right": [KEY_D, JOY_BUTTON_DPAD_RIGHT],
	"run": [KEY_SHIFT, JOY_BUTTON_RIGHT_SHOULDER],
	"crouch": [KEY_CTRL, JOY_BUTTON_X],
	"tablet": [KEY_TAB, JOY_BUTTON_LEFT_SHOULDER],
	"pin": [-MOUSE_BUTTON_LEFT, JOY_BUTTON_A],
	"decoy": [KEY_Q, JOY_BUTTON_B],
	"echo": [KEY_E, JOY_BUTTON_LEFT_STICK],
	"retry": [KEY_R, JOY_BUTTON_Y]
}
const MENU_KEYS := {
	"nav_up": [KEY_UP, JOY_BUTTON_DPAD_UP],
	"nav_down": [KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"nav_left": [KEY_LEFT, JOY_BUTTON_DPAD_LEFT],
	"nav_right": [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"confirm": [KEY_ENTER, JOY_BUTTON_A],
	"back": [KEY_ESCAPE, JOY_BUTTON_B],
	"pause": [KEY_ESCAPE, JOY_BUTTON_START]
}
const AXES := {
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0], "aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0], "aim_down": [JOY_AXIS_RIGHT_Y, 1.0]
}

const SCREEN := Vector2(1280, 960)
const MENU_BG := Color("07121a")
const ROW_BG := Color("173345e8")
const ROW_FOCUS := Color("17404a")
const RULE := Color("37515c")
const ACCENT := Color("84f7de")
const PULSE := Color("ffb451")
const EMBER := Color("ff703d")
const RADAR := Color("2a4951")
const OVERLAY := Color("030c13ce")
const VEIL := Color("0d1d2db0")
const KEYLINE := Color("adcbe434")
const NOTCH := 13.0
const ICON_SIZE := 14.0
const BUTTON_INSET := 75.0
const BRAND_BARS := 6
const BRAND_STEP := 9.0
const TITLE_PEN := 1.48
const TITLE_SHEAR := 0.12
const HEAD_PEN := 1.32
const WASH_ALPHA := 0.50
const MARGIN := 84.0
const HEAD_Y := 50.0
const FOOT_Y := 884.0
const HEAD_POS := Vector2(84, 116)
const HOME_POS := Vector2(84, 140)
const HOME_TYPE := 112.0
const SOLO_POS := Vector2(85, 268)
const HOME_HINT := Vector2(86, 326)
const HINT_TYPE := 24.0
const SMALL := 20.0
const BODY := 27.0
const SUBTITLE := 36.0
const ARROW_SIZE := 11.0
const NAV_HEIGHT := 66.0
const NAV_STEP := 82.0
const NAV_WIDTH := 420.0
const HOME_ROW := Vector2(84, 393)
const HOME_STEP := 60.0
const HOME_HEIGHT := 51.0
const PAUSE_ROW := Vector2(102, 356)
const GUIDE_ROW := Rect2(84, 217, 1112, 74)
const GUIDE_STEP := 88.0
const GUIDE_KEY := 260.0
const GUIDE_BACK := Vector2(430, 778)
const HOME_STATUS := Vector2(84, 818)
const SKY_SEED := 6207
const ROOF_SLOPE := 0.08
const TITLE_SHADE := 0.83
const SIDE_SHADE := 0.53
# 楼外远景使用独立的绘制参数，不参与关卡照明或可见性判定。
const SKYLINE_LIMIT := 350.0
const DUSK_LINE := 458.0
const DUSK_GLASS := Color("203e59")
const DUSK_EAST := Color("4e7480")
const DUSK_WEST := Color("c27c60")
const NIGHT_SKY := Color("162f49")
const MOON_IN := 0.68
const MOON_LIGHT := Color("b2ddea")
const MOON_TILT := 0.52
const MOON_PHASE := 0.53
const NIGHT_HAZE := Color("223b5a")
const NIGHT_ROOF := Color("080f1e")
const SUN_LEVEL := 315.0
const SUN_FALL := 203.0
const SUN_SIZE := 49.0
const SUN_SHARE := 0.27
const SUN_POSITION := 0.56
const SUN_BLEND := 0.21
const SUN_HALO := 0.27
const SUN_BANDS := 9
const SKY_SPECKS := 44
const SKY_CLOUDS := 13
const HAZE_ALPHA := 0.17
const FAR_TOWERS := [
	[473, 102, 14, 32, Color("365567")],
	[557, 123, 27, 57, Color("213e53")]
]
const NEAR_TOWERS := [688, 171, 41, 83, Color("122b3e")]
const ROOFTOPS := [838, 191, 70, 119, Color("0a1b2a")]
const WINDOW_STEP := Vector2i(8, 11)
const WINDOW_SIZE := Vector2(4, 2)
const WINDOW_CHANCE := 0.23
const WINDOW_DIM := 0.22
const WINDOW_LIT := 0.70
const SPIRE_CHANCE := 0.44
const SPIRE_TOP := 39.0
const MAST_BASE := 630.0
const MAST_TIP := 212.0
const MAST_POSITION := 0.57
const MAST_GIRDERS := 9
const MAST_COLOR := Color("081523")
const WIRE_SAG := 48.0
const WIRE_GAP := 16.0
const FACADE_WIDTH := 14.0
const FACADE_LIP := 25.0
const FACADE_CAST := Color("030913b0")
const FACADE_INSET := Color("11232f")
const DISC_CENTER := Vector2(916, 391)
const DISC_RADIUS := 222.0
const DISC_SEGMENTS := 180
const DIAL_MARKS := 120
const DIAL_MAJOR := 10
const HAND_SECONDS := 6.0
const WIND_SECONDS := 3.2
const SCARF_SWAY := 0.055
const HALO_ALPHA := 0.22
const SKY_TOP := Color("071524")
const SKY_MIDDLE := Color("255164")
const SKY_HORIZON := Color("709b99")
const SUN_HIGH := Color("ffdd92")
const SUN_LOW := Color("fb4b2d")
const SKY_LIGHTS := [Color("97dcca"), Color("ffc074"), Color("ff6943")]
const SKY_LAYERS := [
	[494, 115, 19, 52, Color("375c66")],
	[579, 145, 30, 69, Color("203f50")],
	[687, 165, 46, 105, Color("102837")],
	[815, 146, 74, 152, Color("091b29")]
]
const SKY_SHADE := Color("050e17")
const RIDGE := Color("3c626c")
const ROOF_LIP := Color("ef9360")
const OUTLINE := Color("060e19")
const JACKET := Color("142633")
const FOLD := Color("233d48")
const SCARF := Color("ee4824")
const PAUSE_BOX := Rect2(68,211,488,536)
const PACE_BOX := Rect2(580,211,632,536)
const TRIAL_NOTE := Vector2(PAUSE_ROW.x + NAV_WIDTH / 2, PAUSE_BOX.end.y - CELL - BEVEL)
const BUTTON_HOVER := 0.18
const PAUSE_HIT := Rect2(SCREEN.x - CLOCK_PAD - HUD_PAUSE_PAD - FRAME, 0, HUD_PAUSE_PAD - FRAME * 2, CELL)
const RETRY_HIT := Rect2(Vector2(SCREEN.x / 2, RESTART_Y) - KEY_BOX / 2, KEY_BOX)
const REPLAY_HOME_HIT := Rect2(SCRUB.end.x - CLOCK_PAD, RETRY_HIT.position.y, CLOCK_PAD, KEY_BOX.y)
const DIAL_WIDTH := 8.0
const DIAL_TICK := 14.0
const DIAL_GAP := 25.0
const BUTTON_ICON_WIDTH := 2.6
const SOFT_INK := Color("b4ced4")
const SWITCH_SIZE := Vector2(64, 26)
const SWITCH_KNOB := Vector2(27,20)
const STRIP_GAP := 3.0
const TILE := Color("142a3bf2")
const LOGO_POS := Vector2(84,49)
const LEGEND_HEIGHT := 28.0
const LIST_POS := Vector2(84, 218)
const LIST_WIDTH := 484.0
const LIST_STEP := 70.0
const LIST_HEIGHT := 58.0
const SLOT_WIDTH := 60.0
const SLOT_GAP := 6.0
const SLOT_INSET := 10.0
const LOCK_SIZE := 9.0
const LOCK_INK := Color("849ba9")
const LOCK_BG := Color("132735f0")
const COUNTER_POS := Vector2(537, 133)
const STAGE_FOOT := Vector2(638, 799)
const PRACTICE_WIDTH := 208.0
const PREVIEW_PIN := 20.0
const PREVIEW := Rect2(638, 218, 558, 548)
const PREVIEW_SCALE := 0.385
const PREVIEW_PAD := Vector2(32, 88)
const PREVIEW_STATS := Vector2(670, 705)
const SETTINGS_POS := Vector2(152, 220)
const SETTINGS_STEP := 80.0
const SETTINGS_WIDTH := 976.0
const SETTINGS_HEIGHT := 66.0
const TRACK_X := 590.0
const TRACK_WIDTH := 368.0
const TRACK_HEIGHT := 8.0
const VALUE_X := 1042.0
const HELP_POS := Vector2(184, 804)
const BIND_POS := Vector2(152, 238)
const BIND_STEP := 45.0
const BIND_HEIGHT := 41.0
const BIND_FIRST := 680.0
const BIND_GAP := 278.0
const BIND_WIDTH := 248.0
const BIND_HEAD := 192.0
const BIND_FOOT := 833.0
const RESULT_TITLE := Vector2(84, 244)
const RESULT_DETAIL := Vector2(84, 344)
const RESULT_TIME := Vector2(84, 422)
const RESULT_ROW := Vector2(84, 568)
const UNLOCK_POS := Vector2(84, 831)
const RANK_CENTER := Vector2(904, 467)
const RANK_RADIUS := 221.0
const RANK_TYPE := 230.0
const RANK_LABEL := 146.0
const TENTHS := 10
const MENU_LAYER := 5

const LOG_ROW := Vector2(84, 222)
const LOG_GAP := 68.0
const LOG_WIDTH := 456.0
const LOG_TAPE := Rect2(580, 220, 616, 610)
const LOG_MAP := Vector2(620, 295)
const LOG_SCALE := 0.332
const LOG_INK := Color("86ffe3")
const LOG_LINE := Color("344f61")
const LOG_DURATION := 5.0
const LOG_HEADER := Vector2(550, 142)
const LOG_METRICS := Vector2(620, 666)
const LOG_TEXT := Vector2(620, 765)
const LOG_BADGE := 92.0
const LOG_CENTER := Vector2(904, 767)
const LOG_PREVIEW_Y := 734.0
const LOG_ROUTE_PAD := 40.0
const LOG_ROUTE_POINTS := 2
const LOG_GRADE_X := 1110.0
const LOG_TIME_Y := 623.0
const LOG_DIGITS := 74.0
const LOG_TRACE := 3.5
const LOG_ROUTER := 6.5
const LOG_GRADE_Y := 421.0
const LOG_OUTER := 54.0
const LOG_HALO := 17.0

const LINK_MUTE := 6 * HZ
const LINK_RANGE := CELL * 0.87
const LINK_GLOW := 0.8
const LINK_WAIT := 0.35
const LINK_RUNE := [Vector2(0,-20),Vector2(18,12),Vector2(-18,12)]
const LINK_ANGLE := PI / 3
const LINK_SWING := 1.4 * HZ
const LINK_PIPS := 6
const LINK_FADE := 0.28
const LINK_TINT := Color("46e9ff")
const NOTE_FONT := 22.0
const NOTE_Y := 117.0
const NOTE_LOW := 799.0
const NOTE_LIMIT := 690.0
const NOTE_SIZE := 44.0
const NOTE_TICKS := HZ * 3
const NOTE_FIRST := HZ * 7
const NOTE_FADE := HZ / 3
const NOTE_AVOID := 6 * CELL
const MUTE_RING := CELL * 0.94
const PULSE_PERIOD := 6 * HZ
const PULSE_DANGER := 4 * HZ
const PULSE_CROSS := 8.0
const PULSE_CLEAR := Color("76ffd8")
const PULSE_LOCK := Color("ff4157")
const PULSE_DARK := Color("0d1424")
const PULSE_END := 9.0

# 盲猜六秒。各轮候选为关号、巡逻单位序号。按实机物理帧推演。
const FORECAST_SAVE := "user://forecast.json"
const FORECAST_ROUTES := [
	[[4,0], [4,1], [5,0], [5,1], [6,0], [7,0], [7,1]],
	[[3,0], [5,0], [5,1], [8,0], [8,1]],
	[[2,0], [6,2]]
]
const FORECAST_WATCH := 3 * HZ
const FORECAST_GAP := 6 * HZ
const FORECAST_RATE := 3.0
const FORECAST_FIRST_TURN := Vector2(1.75, 2.5)
const FORECAST_FINAL_TURN := Vector2(0.35, 1.7)
const FORECAST_HIT := 0.5
const FORECAST_MISS := 6.0
const FORECAST_MAP := Rect2(64,206,768,576)
const FORECAST_PANEL := Rect2(868,196,348,596)
const FORECAST_DATE := Vector2(120,51)
const FORECAST_BEST := Vector2(1050,49)
const FORECAST_TITLE := Vector2(64,98)
const FORECAST_TAG := Vector2(349,118)
const FORECAST_ROW := Rect2(701,98,161,54)
const FORECAST_ROW_STEP := 177.0
const FORECAST_STATE := Vector2(1042,240)
const FORECAST_DIAL := Vector2(1042,435)
const FORECAST_RADIUS := 115.0
const FORECAST_DIGITS := 56.0
const FORECAST_SUB := Vector2(1042,474)
const FORECAST_LINE := Vector2(902,596)
const FORECAST_TEXT := Vector2(1042,640)
const FORECAST_GAP_Y := 48.0
const FORECAST_HOME := Rect2(60,828,248,68)
const FORECAST_AGAIN := Rect2(326,828,224,68)
const FORECAST_ACTION := Rect2(868,828,348,68)
const FORECAST_HINT := Vector2(711,851)
const FORECAST_PIN := 23.0
const FORECAST_STOP := Vector2(118,48)
const FORECAST_FOCUS := 1.8
const FORECAST_MARK := Color("68fff2")
const FORECAST_ARM := 54.0
const FORECAST_STICK := 10.0 * CELL
const FORECAST_SOUND_DB := -7.0

const HELL_SECONDS := 90
const HELL_CLOCK := Vector2(SCREEN.x/2,(CELL-BAR_TYPE)/2)
const HELL_SAVE := "user://hell.json"
const HELL_HOME := Rect2(844,752,350,68)
const HELL_DESC := Vector2(84, 239)
const HELL_PANEL := Rect2(650,221,546,553)
const HELL_PREVIEW := Vector2(683,302)
const HELL_SCALE := 0.375
const HELL_DETAILS := Vector2(690,716)
const HELL_TITLE := Vector2(698,251)
const HELL_ACTIONS := Vector2(84,606)
const HELL_LINE := 63.0
const HELL_PROMPT := Vector2(84,809)
const HELL_ALERT := Color("ff766a")
const HELL_BG := Color("341923ed")
const HELL_TAG := Vector2(1028,254)

# 战报用 16:9 的独立画布，和当前窗口分辨率无关。
const CARD_SIZE := Vector2i(1200,675)
const CARD_CANVAS := Vector2i(1360,765)
const CARD_DAILY := Rect2(568,828,282,68)
const CARD_HELL := Rect2(84,452,404,68)
const CARD_SKY := Vector2(94,0)
const CARD_FIELD := Rect2(0,0,685,765)
const CARD_SHADE := Color("07121ad8")
const CARD_BRAND := Vector2(72,65)
const CARD_BRAND_TEXT := Vector2(149,58)
const CARD_DATE := Vector2(72,162)
const CARD_LABEL := Vector2(70,212)
const CARD_TOTAL := Vector2(63,313)
const CARD_MAX := Vector2(415,390)
const CARD_SCORE_SIZE := 161.0
const CARD_TIME_SIZE := 105.0
const CARD_TIME_LIMIT := 560.0
const CARD_BADGE := Vector2(72,454)
const CARD_ROUND := Rect2(72,517,165,83)
const CARD_STEP := 186
const CARD_INDEX := Vector2(14,14)
const CARD_DIGIT := Vector2(103,19)
const CARD_VALUE_SIZE := 44.0
const CARD_BEST := Vector2(72,648)
const CARD_FOOT := Vector2(72,705)
const CARD_EDGE := Rect2(27,27,1306,711)
const CARD_TAG := Rect2(1083,666,228,50)
