class_name LoadingScreen
extends CanvasLayer
## The loading screen between scenes - driving from home to a job, and back:
## the screen fades to black, shows a line of text (e.g. "Driving to
## Tutorial House...") with dots ticking along, loads the next scene in the
## background, swaps to it and fades back in.
##
## It sits on the tree's root, not in a scene, so it stays up while the old
## scene goes and the new one comes. Start one with LoadingScreen.go_to.

## How long (s) the screen takes to fade to black, and back in at the end.
const FADE_TIME := 0.4
## The least time (s) the text shows, even if the scene loads faster - long
## enough to read it and feel the drive.
const MIN_SHOW_TIME := 2.0
## How often (s) another dot is added after the text.
const DOT_TIME := 0.35

var _path: String
var _text: String
var _black: ColorRect
var _label: Label


## Fades out, loads the scene at `path` and switches to it, showing `text`
## meanwhile.
static func go_to(path: String, text: String) -> void:
	var screen := LoadingScreen.new()
	screen._path = path
	screen._text = text.trim_suffix("...")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(screen)


func _ready() -> void:
	layer = 200  # over everything, the HUD and door fades too
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_STOP  # no clicks get through
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_label = Label.new()
	_label.theme = MenuWindow.PIXEL_THEME
	_label.add_theme_font_size_override("font_size", 27)
	_label.add_theme_color_override("font_color", Color(0.86, 0.8, 0.68))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.modulate.a = 0.0
	_black.add_child(_label)
	_run()


func _run() -> void:
	var tween := create_tween()
	tween.tween_property(_black, "color:a", 1.0, FADE_TIME)
	await tween.finished
	ResourceLoader.load_threaded_request(_path)
	_label.modulate.a = 1.0
	var shown := 0.0
	while shown < MIN_SHOW_TIME \
			or ResourceLoader.load_threaded_get_status(_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_label.text = _text + ".".repeat(int(shown / DOT_TIME) % 4)
		await get_tree().process_frame
		shown += get_process_delta_time()
	var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
	if scene == null:
		push_error("Couldn't load %s" % _path)
		queue_free()
		return
	get_tree().change_scene_to_packed(scene)
	# Let the new scene set itself up (camera, lights) before fading in.
	await get_tree().process_frame
	await get_tree().process_frame
	tween = create_tween()
	tween.tween_property(_label, "modulate:a", 0.0, FADE_TIME / 2.0)
	tween.tween_property(_black, "color:a", 0.0, FADE_TIME)
	await tween.finished
	queue_free()
