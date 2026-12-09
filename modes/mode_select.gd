extends Control

const UI_FONT = preload("res://assets/fonts/village-ui.otf")
const PunchPreview = preload("res://modes/gift_punch/preview.gd")
const PUNCH_SCENE := "res://modes/gift_punch/game.tscn"
const DELIVERY_SCENE := "res://main.tscn"
const CREAM := Color("#fff1d2")
const MUTED := Color("#d1dbef")
const GOLD := Color("#ffd299")

@onready var body: VBoxContainer = $Panel/Body
var choices: VBoxContainer
var preview: PunchPreview
var punch_button: Button
var back_button: Button
var start_button: Button

func _ready() -> void:
	preload("res://modes/shared/fonts.gd").install()
	get_window().title = "리듬 산타"
	var ui_theme := Theme.new()
	ui_theme.default_font = UI_FONT
	ui_theme.default_font_size = 26
	ui_theme.set_color("font_color", "Label", CREAM)
	theme = ui_theme

	var frame := surface(Color("#131a34f5"), Color("#97a6c8"), 28)
	frame.content_margin_left = 30.0
	frame.content_margin_right = 30.0
	frame.content_margin_top = 27.0
	frame.content_margin_bottom = 26.0
	$Panel.add_theme_stylebox_override("panel", frame)
	body.add_child(caption("리듬 산타", 72, CREAM))

	choices = VBoxContainer.new()
	choices.name = "Choices"
	choices.add_theme_constant_override("separation", 16)
	body.add_child(choices)
	choices.add_child(caption("어떤 게임을 할까요?", 30, GOLD))
	var delivery := mode_button("선물 배달", true)
	delivery.pressed.connect(open_delivery)
	choices.add_child(delivery)
	choices.add_child(caption("박자만큼 누르고 떼어 선물을 배달해요.", 26, MUTED))
	punch_button = mode_button("선물펀치", false)
	punch_button.pressed.connect(show_preview)
	choices.add_child(punch_button)
	choices.add_child(caption("30초 동안 음표 상자를 두드려요.", 26, MUTED))

	preview = PunchPreview.new()
	preview.name = "GiftPunchGuide"
	body.add_child(preview)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	preview.add_child(actions)
	back_button = mode_button("게임 선택", false)
	back_button.custom_minimum_size.y = 83
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.add_theme_font_size_override("font_size", 30)
	back_button.pressed.connect(show_choices)
	actions.add_child(back_button)
	start_button = mode_button("펀치 시작", true)
	start_button.custom_minimum_size.y = 83
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.add_theme_font_size_override("font_size", 30)
	start_button.pressed.connect(func(): get_tree().change_scene_to_file(PUNCH_SCENE))
	actions.add_child(start_button)
	preview.hide()
	delivery.grab_focus()

func open_delivery() -> void:
	get_tree().change_scene_to_file(DELIVERY_SCENE)

func show_preview() -> void:
	choices.hide()
	preview.show()
	start_button.grab_focus()

func show_choices() -> void:
	preview.hide()
	choices.show()
	punch_button.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if preview.visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		show_choices()
		get_viewport().set_input_as_handled()

func caption(value: String, size_px: int, ink: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_color_override("font_color", ink)
	result.add_theme_font_size_override("font_size", size_px)
	return result

func mode_button(value: String, primary: bool) -> Button:
	var result := Button.new()
	result.text = value
	result.custom_minimum_size.y = 119
	result.add_theme_font_size_override("font_size", 36)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		result.add_theme_color_override(state, CREAM)
	result.add_theme_stylebox_override("normal", surface(Color("#a12d45") if primary else Color("#263c58"),
		Color("#eda4a3") if primary else Color("#7faabd"), 20))
	result.add_theme_stylebox_override("hover", surface(Color("#b73a53") if primary else Color("#345470"), CREAM, 20))
	result.add_theme_stylebox_override("pressed", surface(Color("#81223a") if primary else Color("#1b2e48"), GOLD, 20))
	result.add_theme_stylebox_override("focus", surface(Color.TRANSPARENT, GOLD, 20))
	return result

func surface(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(2)
	result.set_corner_radius_all(radius)
	return result
