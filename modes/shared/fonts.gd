extends RefCounted
## The game's three faces and its type scale. Screens ask for a size here instead of inventing one.
##
## UI       Snowfield Sans Medium (Pretendard subset, tools/font_ui.py): body text and labels.
## BOLD     Snowfield Sans Bold: buttons, titles, numbers in rows.
## DISPLAY  Jua (unmodified, OFL): the logo, grades, medals and the one big number of a screen.

const UI = preload("res://assets/fonts/ui-medium.otf")
const BOLD = preload("res://assets/fonts/ui-bold.otf")
const DISPLAY = preload("res://assets/fonts/display-jua.woff2")

# Six steps: caption, body, emphasis, title, headline, hero number.
const SCALE := [18, 22, 28, 36, 52, 84]
const BODY := 22

## The scale step nearest to a requested size, so old call sites land on the scale.
static func step(px: int) -> int:
	var best: int = SCALE[0]
	for size in SCALE:
		if absi(size - px) < absi(best - px):
			best = size
	return best

## Body text is Medium; titles and emphasis are Bold; headline and hero sizes use the display face.
static func face_for(px: int) -> Font:
	var size := step(px)
	if size >= 52:
		return DISPLAY
	if size >= 28:
		return BOLD
	return UI

static func install() -> void:
	# Jua covers common Hangul and digits; symbols it lacks (× · →) and rare syllables come from Bold.
	var display: Font = DISPLAY
	if not display.fallbacks.has(BOLD):
		display.fallbacks = [BOLD]
	var bold: Font = BOLD
	if not bold.fallbacks.has(UI):
		bold.fallbacks = [UI]
