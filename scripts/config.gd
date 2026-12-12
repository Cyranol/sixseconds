extends RefCounted

const MAP := "res://data/map_%02d.json"
const SAVE := "user://progress.json"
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
const DECOY_HUD := Rect2(1028, 32, 234, 32)
const DECOY_RING := CELL * 0.72
const NOISE_ALPHA := {CROUCH: 0.12, WALK: 0.28, RUN: 0.5}
const NOISE_WIDTH := 1.5
const NOISE_SEGMENTS := 128
const NOISE_PULSE := 1.15
const NOISE_SECONDS := 0.45
const NOISE_DASHES := 48
const LIGHT_ANGLE := deg_to_rad(60.0)
const LIGHT_RANGE := 8 * CELL
const CROUCH_ANGLE := deg_to_rad(42.0)
const CROUCH_RANGE := 5 * CELL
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
const SAMPLE_TICKS := HZ / SAMPLE_HZ
const SIGHT_TICKS := roundi(0.1 * HZ)
const CAPACITY := 12 * SAMPLE_HZ
const MS_PER_SECOND := 1000
const SAMPLE_MS := MS_PER_SECOND / SAMPLE_HZ
const DELAYS_MS := [0, 3000, 6000, 9000, 12000]
const MAX_MARKS := 3

const AUDIO_RATE := 22050
const SAMPLE_BYTES := 2
const PCM_PEAK := 32767
const AUDIO_SEED := 6044
const CLICK_FADE := 0.002
const NOISE_FILTER := 0.32
const STEP_PITCH := 0.045
const CHASE_STEP := roundi(0.25 * HZ)
const PAW_STEP := roundi(0.31 * HZ)
const PAW_CHASE := roundi(0.18 * HZ)
const MASTER_VOICES := 3
# 叠加短音层。各列依次为起点秒、长度秒、起止频率、音调增益、噪声增益、衰减率。
const VOICES := {
	"crouch": [[0, .09, 140, 85, .035, .045, 34]],
	"walk": [[0, .13, 154, 65, .17, .08, 25], [.038, .09, 315, 210, .04, .085, 42]],
	"run": [[0, .15, 173, 58, .27, .22, 22], [.036, .09, 390, 210, .06, .18, 35]],
	"boot": [[0, .19, 108, 45, .32, .17, 19], [.012, .1, 530, 285, .095, .13, 36],
		[.076, .1, 162, 70, .13, .12, 34]],
	"rush": [[0, .17, 125, 45, .38, .25, 19], [.01, .09, 619, 370, .12, .22, 39],
		[.047, .12, 187, 76, .16, .16, 32]],
	"paw": [[0, .06, 1340, 720, .13, .18, 76], [.019, .058, 950, 650, .135, .14, 60],
		[.045, .094, 225, 98, .16, .1, 39]],
	"radio": [[0, .15, 840, 820, .074, .28, 14], [.072, .09, 1160, 1090, .1, .064, 25]],
	"sniff": [[0, .12, 230, 420, .065, .31, 11], [.14, .1, 240, 485, .057, .27, 16]],
	"chase": [[0, .16, 370, 413, .18, .04, 11], [.105, .26, 740, 760, .175, .032, 14]],
	"alarm": [[0, .32, 410, 820, .17, .035, 3], [.32, .34, 410, 820, .155, .03, 4]],
	"power_off": [[0, .09, 390, 65, .22, .26, 25], [.035, .55, 278, 42, .145, .035, 4]],
	"power_on": [[0, .22, 115, 394, .14, .044, 8], [.12, .22, 588, 588, .08, 0, 14]],
	"open": [[0, .082, 660, 1050, .073, .029, 26]],
	"close": [[0, .065, 760, 440, .055, .019, 30]],
	"arm": [[0, .085, 1080, 980, .088, .08, 35], [.064, .12, 540, 490, .093, .05, 27]]
}
const PAN := 2.0
const EAR_RANGE := 18 * CELL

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
const FLOOR := Color("08131e")
const GRID := Color("769cab18")
const SHADE := Color("070e16b0")
const WALL := Color("294351")
const WALL_TOP := Color("708d98")
const WALL_SIDE := Color("132733")
const METAL := Color("425e6a")
const SEAM := Color("142834")
const DECK_PITCH := 2 * CELL
const DECK_STEEL := Color("75b6c309")
const DECK_BOLT := Color("7898aa32")
const DECK_SHADOW := Color("01081038")
const DECK_STAMP := Color("6ea1b21c")
const DECK_SLOPE := Vector2(0.38, 1)
const DECK_LIGHT := Color("ff9854")
const DECK_ICE := Color("67c7d5")
const LIGHT_PITCH := 6
const SIDE_LIGHTS := 3
const SHADOW_LAYERS := 3
const LIGHT_POOL := CELL * 2.75
const LIGHT_SPILL := 0.21
const STRIP_LENGTH := 0.78 * CELL
const WINDOW_BANDS := 4
const WINDOW_GAP := 17.0
const WINDOW_LIGHT := Color("ffd3a00f")
const VENT_PITCH := 6
const VENT_SLOTS := 3
const VENT_LENGTH := 8
const PANEL := Color("0b212b")
const SCAN_GRID := Color("26728162")
const PLAN_WALL := Color("32596a")
const PLAN_LINE := Color("69979f")
const FRAME_INK := Color("061018")
const FLOOR_GLOW := Color("26526172")
const LAMP_WASH := 0.28
const LAMP_RANGE := 2.0 * CELL
const ACTOR_GLOW := 4.0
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
const EVENT_RADIUS := 10.0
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
const GLYPH_GAP := 2.0
const LATIN_ADVANCE := 11.0
const PEN := 1.12
const ASCII_MAX := 127

const PAD_RADIUS := CELL * 0.7
const ARCHIVE_INK := Color("afa2ff")
const ARCHIVE_RADIUS := CELL * 0.46
const ARCHIVE_HUD := Vector2(1074, 932)
const ARCHIVE_TOTAL := Vector2(904, 735)
const PAD_INK := Color("ffd36b")
const EXIT_INK := Color("73ffc2")
const DOG_INK := Color("e5a5ff")
const DOG_RING_ALPHA := 0.36
const DOG_RING_WIDTH := 2.0
const DOG_TICKS := 4
const DOG_TICK_LENGTH := 14.0
const GLARE_FILL := Color("ffe69a38")
const GLARE_EDGE := Color("ffe69ac0")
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
const OPTION_ROWS := ["volume", "opacity", "assist", "vision_mode", "bind", "back"]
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
const ROW_BG := Color("10212bdf")
const ROW_FOCUS := Color("17404a")
const RULE := Color("37515c")
const ACCENT := Color("84f7de")
const PULSE := Color("ffb451")
const EMBER := Color("ff703d")
const RADAR := Color("2a4951")
const OVERLAY := Color("030c13ce")
const VEIL := Color("06121bca")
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
const HOME_POS := Vector2(84, 175)
const HOME_TYPE := 112.0
const SOLO_POS := Vector2(85, 316)
const HOME_HINT := Vector2(86, 389)
const HINT_TYPE := 24.0
const SMALL := 20.0
const BODY := 27.0
const SUBTITLE := 36.0
const ARROW_SIZE := 11.0
const NAV_HEIGHT := 66.0
const NAV_STEP := 82.0
const NAV_WIDTH := 420.0
const HOME_ROW := Vector2(84, 474)
const PAUSE_ROW := Vector2(430, 396)
const HOME_STATUS := Vector2(84, 818)
const SKY_SEED := 6207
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
const PAUSE_BOX := Rect2(380,251,520,431)
const DIAL_WIDTH := 8.0
const DIAL_TICK := 14.0
const DIAL_GAP := 25.0
const BUTTON_ICON_WIDTH := 2.6
const SOFT_INK := Color("b4ced4")
const SWITCH_SIZE := Vector2(64, 26)
const SWITCH_KNOB := Vector2(27,20)
const STRIP_GAP := 3.0
const TILE := Color("0b1a24ed")
const LOGO_POS := Vector2(84,49)
const LEGEND_HEIGHT := 28.0
const LIST_POS := Vector2(84, 218)
const LIST_WIDTH := 484.0
const LIST_STEP := 70.0
const LIST_HEIGHT := 58.0
const PREVIEW := Rect2(638, 218, 558, 548)
const PREVIEW_SCALE := 0.385
const PREVIEW_PAD := Vector2(32, 88)
const PREVIEW_STATS := Vector2(670, 705)
const SETTINGS_POS := Vector2(152, 220)
const SETTINGS_STEP := 95.0
const SETTINGS_WIDTH := 976.0
const SETTINGS_HEIGHT := 78.0
const TRACK_X := 590.0
const TRACK_WIDTH := 368.0
const TRACK_HEIGHT := 8.0
const VALUE_X := 1042.0
const HELP_POS := Vector2(184, 804)
const BIND_POS := Vector2(152, 238)
const BIND_STEP := 48.0
const BIND_HEIGHT := 44.0
const BIND_FIRST := 680.0
const BIND_GAP := 278.0
const BIND_WIDTH := 248.0
const BIND_HEAD := 192.0
const BIND_FOOT := 833.0
const RESULT_TITLE := Vector2(84, 244)
const RESULT_DETAIL := Vector2(84, 344)
const RESULT_TIME := Vector2(84, 422)
const RESULT_ROW := Vector2(84, 568)
const RANK_CENTER := Vector2(904, 467)
const RANK_RADIUS := 221.0
const RANK_TYPE := 230.0
const RANK_LABEL := 146.0
const TENTHS := 10
const MENU_LAYER := 5
