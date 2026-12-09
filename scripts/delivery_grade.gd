extends RefCounted

const DISPLAY_ORDER := ["perfect", "great", "good", "okay", "bad", "miss"]
const FEEDBACK := {
	"miss": {"label": "놓쳤어요", "accent": Color("#b9bfd6"), "rank": -1},
	"bad": {"label": "별로예요", "accent": Color("#f3aab7"), "wrap": Color("#826379"),
		"rank": 0, "flight": 0.45, "settle": 0.38, "pulse_ms": 10, "sound": "snow"},
	"okay": {"label": "보통이에요", "accent": Color("#edbf92"), "wrap": Color("#b98268"),
		"rank": 1, "flight": 0.40, "settle": 0.43, "pulse_ms": 19, "sound": "okay"},
	"good": {"label": "보통이에요", "accent": Color("#9be6c7"), "wrap": Color("#287d63"),
		"rank": 2, "flight": 0.37, "settle": 0.46, "pulse_ms": 28, "sound": "good"},
	"great": {"label": "훌륭해요", "accent": Color("#ffc891"), "wrap": Color("#bc4e54"),
		"rank": 3, "flight": 0.36, "settle": 0.50, "pulse_ms": 42, "sound": "great"},
	"perfect": {"label": "최고예요", "accent": Color("#ffe68b"), "wrap": Color("#d6a34a"),
		"rank": 4, "flight": 0.34, "settle": 0.55, "pulse_ms": 58, "sound": "perfect"},
}

static func delivered(grade: String) -> bool:
	return FEEDBACK.get(grade, {}).get("rank", -1) > 0

static func keeps_combo(grade: String) -> bool:
	return FEEDBACK.get(grade, {}).get("rank", -1) >= 2

static func for_accuracy(percent: float) -> String:
	if percent >= 95.0:
		return "perfect"
	if percent >= 90.0:
		return "great"
	if percent >= 80.0:
		return "good"
	if percent >= 60.0:
		return "okay"
	return "bad"
