extends RefCounted
## The game's UI palette and surfaces, shared by 선물배달, 선물펀치 and the game picker.
## web/shell.html mirrors these values as CSS variables (--night, --glass, --gold ...).
##
## Rules (planning/design-review.md, step 2):
## - Screens take colors from here; no new Color("#...") for UI chrome.
## - Three corner sizes: SMALL (chips, insets), MEDIUM (buttons, cards, panels), PILL.
## - Surfaces are told apart by fill and shadow, not borders. A border means "selected" or "focused".
## Gameplay art (track, board, village) keeps its own colors; it is illustration, not chrome.

# Night: the backdrop and everything sunk into it.
const NIGHT := Color("#0b1026")
const OUTLINE := Color("#0d1226")      # text outlines over art
const GLASS := Color("#141b38cc")      # floating panels: the art still shows through
const VEIL := Color("#0b1026d0")       # dims the scene behind a panel
const INSET := Color("#0b102680")      # wallet lines, progress tracks
const CARD := Color("#263256")         # read-only cards on a panel
const RAISED := Color("#34466e")       # secondary buttons and song cards
const LINE := Color("#ffffff1f")       # the one hairline a panel keeps
const SHADOW := Color("#02040e8c")

# Ink.
const INK := Color("#fff1d2")          # cream text
const INK_SOFT := Color("#ccd6ec")     # secondary text
const INK_DARK := Color("#151534")     # text on light fills

# Accents: at most two per screen.
const GOLD := Color("#ffd299")         # the main accent: rewards, gifts, focus
const GOLD_DEEP := Color("#d6a34a")
const BERRY := Color("#c4435c")        # the one button that starts something
const ICE := Color("#9fe8ff")          # time, the world map
const TEAL := Color("#1f7487")
const PINE := Color("#9be6c7")         # fresh, cleared
const ROSE := Color("#ff8fa3")
const WARN := Color("#ffb59e")         # short of gifts
const DANGER := Color("#ff8f8f")       # time running out
const SELECTED := Color("#dfe9fd")     # chosen tab

const Motion = preload("res://modes/shared/motion.gd")
const Decor = preload("res://modes/shared/decor.gd")

const SMALL := 12
const MEDIUM := 20
const PILL := 999

static func flat(fill: Color, radius := MEDIUM) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style

## A floating panel: dark glass, one hairline, and a soft drop shadow that lifts it off the art.
## A floating panel: glass with a soft shadow, a gold-foil line inside and snow on the top edge.
static func panel() -> StyleBox:
	var style := flat(GLASS, MEDIUM + 8)
	style.border_color = LINE
	style.set_border_width_all(1)
	style.shadow_color = SHADOW
	style.shadow_size = 24
	style.shadow_offset = Vector2(0, 10)
	return Decor.Frost.new(style)

## A read-only card on a panel. `tint` gives it an accent wash instead of the plain card fill.
static func card(tint := Color.TRANSPARENT) -> StyleBoxFlat:
	return flat(CARD if tint.a == 0.0 else Color(tint, 0.16), MEDIUM)

## A sunken line or track: wallet text, progress bars.
static func inset(fill := INSET, radius := SMALL) -> StyleBoxFlat:
	var style := flat(fill, radius)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

## A focus ring: the only border a button shows.
static func focus(radius := MEDIUM) -> StyleBoxFlat:
	var style := flat(Color.TRANSPARENT, radius)
	style.border_color = GOLD
	style.set_border_width_all(3)
	style.draw_center = false
	return style

## A chunky game button: a darker lip under the face that sinks away when pressed.
static func lip(face: Color, pressed := false) -> StyleBoxFlat:
	var style := flat(face, MEDIUM)
	style.border_color = face.darkened(0.45)
	style.border_width_bottom = 2 if pressed else 8
	style.content_margin_top = 8.0 if pressed else 2.0
	return style

static func style_button(element: Button, face: Color, padding := -1.0) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		element.add_theme_color_override(state, INK)
	var styles := {"normal": lip(face), "hover": lip(face.lightened(0.08)), "pressed": lip(face.darkened(0.1), true)}
	# The one start button is gift-wrapped; every chunky button catches light on its top edge.
	var gift_wrap := face == BERRY
	for key in styles:
		var style: StyleBoxFlat = styles[key]
		style.content_margin_left = padding
		style.content_margin_right = padding
		element.add_theme_stylebox_override(key, Decor.Wrap.new(style, gift_wrap))
	element.add_theme_stylebox_override("focus", focus())
	Motion.pressable(element)
	_shift_for_icon(element)

## Puts one of the game's icons (assets/ui/icons, same style as the lobby) just before the button text,
## the two centered together. Without text the icon sits alone in the middle.
static func set_icon(element: Button, name: String, size := 30) -> void:
	element.set_meta("icon_texture", load("res://assets/ui/icons/%s.svg" % name))
	element.set_meta("icon_size", size)
	if not element.has_meta("icon_drawn"):
		element.set_meta("icon_drawn", true)
		element.draw.connect(_draw_icon.bind(element))
	_shift_for_icon(element)
	element.queue_redraw()

const ICON_GAP := 10.0
const STATE_STYLES := ["normal", "pressed", "hover", "disabled", "hover_pressed"]

## Makes room for the icon on the left so text and icon center as one group. Returns true if a margin changed.
static func _shift_for_icon(element: Button) -> bool:
	if not element.has_meta("icon_texture"):
		return false
	var shift := float(element.get_meta("icon_size")) + ICON_GAP if not element.text.is_empty() else 0.0
	var changed := false
	for key in STATE_STYLES:
		if not element.has_theme_stylebox_override(key):
			continue
		var style := element.get_theme_stylebox(key)
		var old := float(style.get_meta("icon_shift", 0.0))
		if old != shift:
			var base := maxf(0.0, style.get_content_margin(SIDE_LEFT) - old)
			style.set_meta("icon_shift", shift)
			style.content_margin_left = base + shift
			changed = true
	return changed

static func _draw_icon(element: Button) -> void:
	var texture: Texture2D = element.get_meta("icon_texture")
	var size: float = element.get_meta("icon_size")
	var has_text := not element.text.is_empty()
	# Text was set or cleared since the last layout: fix the margin and draw once more.
	if _shift_for_icon(element):
		element.queue_redraw.call_deferred()
	var mode := element.get_draw_mode()
	var key: String = {Button.DRAW_PRESSED: "pressed", Button.DRAW_HOVER: "hover", Button.DRAW_DISABLED: "disabled",
		Button.DRAW_HOVER_PRESSED: "hover_pressed"}.get(mode, "normal")
	var style := element.get_theme_stylebox(key)
	var left := style.get_content_margin(SIDE_LEFT)
	var right := style.get_content_margin(SIDE_RIGHT)
	var top := style.get_content_margin(SIDE_TOP)
	var bottom := style.get_content_margin(SIDE_BOTTOM)
	var middle := Vector2((left + element.size.x - right) * 0.5, (top + element.size.y - bottom) * 0.5)
	var at := middle.x - size * 0.5
	if has_text:
		var font := element.get_theme_font("font")
		var width := font.get_string_size(element.text, HORIZONTAL_ALIGNMENT_LEFT, -1, element.get_theme_font_size("font_size")).x
		at = middle.x - width * 0.5 - ICON_GAP - size
	var tint := Color(1, 1, 1, 0.45) if element.disabled else Color.WHITE
	element.draw_texture_rect(texture, Rect2(Vector2(at, middle.y - size * 0.5), Vector2(size, size)), false, tint)

## A low, borderless button for secondary actions: readable, but never mistaken for a start button.
static func style_quiet(element: Button) -> void:
	for state in ["font_color", "font_pressed_color", "font_focus_color"]:
		element.add_theme_color_override(state, INK_SOFT)
	element.add_theme_color_override("font_hover_color", INK)
	element.add_theme_stylebox_override("normal", flat(Color(1, 1, 1, 0.04), SMALL))
	element.add_theme_stylebox_override("hover", flat(Color(1, 1, 1, 0.10), SMALL))
	element.add_theme_stylebox_override("pressed", flat(Color(1, 1, 1, 0.10), SMALL))
	element.add_theme_stylebox_override("focus", focus(SMALL))
	Motion.pressable(element)
	_shift_for_icon(element)

## A toggle that turns light when chosen (tabs, play-style choice).
static func style_choice(element: Button) -> void:
	style_button(element, RAISED)
	element.add_theme_color_override("font_pressed_color", INK_DARK)
	element.add_theme_color_override("font_hover_pressed_color", INK_DARK)
	element.add_theme_stylebox_override("pressed", flat(SELECTED))
	element.add_theme_stylebox_override("hover_pressed", flat(SELECTED))
