extends Control

const Fonts = preload("res://modes/shared/fonts.gd")
const UI_FONT = Fonts.UI
const PunchPreview = preload("res://modes/gift_punch/preview.gd")
const PUNCH_SCENE := "res://modes/gift_punch/game.tscn"
const DELIVERY_SCENE := "res://main.tscn"
const Kit = preload("res://modes/shared/ui_kit.gd")
const CREAM := Kit.INK
const MUTED := Kit.INK_SOFT
const GOLD := Kit.GOLD

@onready var body: VBoxContainer = $Panel/Body
var choices: VBoxContainer
var preview: PunchPreview
var punch_button: Button
var back_button: Button
var start_button: Button

func _ready() -> void:
	Fonts.install()
	get_window().title = "리듬 산타"
	var ui_theme := Theme.new()
	ui_theme.default_font = UI_FONT
	ui_theme.default_font_size = Fonts.BODY
	ui_theme.set_color("font_color", "Label", CREAM)
	theme = ui_theme

	var frame := Kit.panel()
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
	var delivery := mode_button("선물배달", true)
	Kit.set_icon(delivery, "songs", 52)
	delivery.pressed.connect(open_delivery)
	choices.add_child(delivery)
	choices.add_child(caption("박자만큼 누르고 떼어 선물을 배달해요.", 26, MUTED))
	punch_button = mode_button("선물펀치", false)
	Kit.set_icon(punch_button, "gift", 52)
	punch_button.pressed.connect(show_preview)
	choices.add_child(punch_button)
	choices.add_child(caption("30초 동안 음표 상자를 두드려요.", 26, MUTED))

	preview = PunchPreview.new()
	preview.name = "GiftPunchGuide"
	body.add_child(preview)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	preview.add_child(actions)
	back_button = mode_button("게임 고르기", false)
	Kit.set_icon(back_button, "games", 36)
	back_button.custom_minimum_size.y = 83
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.add_theme_font_size_override("font_size", Fonts.step(30))
	back_button.pressed.connect(show_choices)
	actions.add_child(back_button)
	start_button = mode_button("펀치 시작", true)
	Kit.set_icon(start_button, "play", 40)
	start_button.custom_minimum_size.y = 83
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.add_theme_font_size_override("font_size", Fonts.step(30))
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
	var px := Fonts.step(size_px)
	result.add_theme_font_size_override("font_size", px)
	result.add_theme_font_override("font", Fonts.face_for(px))
	return result

func mode_button(value: String, primary: bool) -> Button:
	var result := Button.new()
	result.text = value
	result.custom_minimum_size.y = 119
	result.add_theme_font_size_override("font_size", 36)
	result.add_theme_font_override("font", Fonts.BOLD)
	Kit.style_button(result, Kit.BERRY if primary else Kit.RAISED)
	return result
