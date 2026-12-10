extends RefCounted
## The game's own UI materials, drawn as vectors so they stay sharp at any screen size
## (planning/design-review.md, step 4). Same flat, rounded look as the lobby's SVG icons.
##   Frost  a floating panel: glass, a thin gold-foil line inside, and a snow cap on the top edge
##   Wrap   a button face: gift-wrap stripes and a gold ribbon edge on the main button, a top gloss on the rest

const SNOW := Color("#f4f8ff")
const SNOW_SHADE := Color("#bcd0f0")
const FOIL := Color("#ffd29973")

class Shapes:
	## Corner arcs of a rounded rectangle as a polygon (clockwise from the top-left).
	static func rounded(rect: Rect2, radius: float, steps := 5) -> PackedVector2Array:
		var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var points := PackedVector2Array()
		var corners := [
			[Vector2(rect.position.x + r, rect.position.y + r), PI],
			[Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5],
			[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
			[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
		]
		for corner in corners:
			for i in range(steps + 1):
				var angle: float = corner[1] + PI * 0.5 * i / steps
				points.append(corner[0] + Vector2(cos(angle), sin(angle)) * r)
		return points

	static func sparkle(canvas: RID, at: Vector2, size: float, color: Color) -> void:
		var thin := size * 0.28
		var points := PackedVector2Array([at + Vector2(0, -size), at + Vector2(thin, -thin), at + Vector2(size, 0),
			at + Vector2(thin, thin), at + Vector2(0, size), at + Vector2(-thin, thin), at + Vector2(-size, 0), at + Vector2(-thin, -thin)])
		RenderingServer.canvas_item_add_polygon(canvas, points, PackedColorArray([color]))


class Frost extends StyleBox:
	var base: StyleBoxFlat

	func _init(body: StyleBoxFlat) -> void:
		base = body

	func _draw(canvas: RID, rect: Rect2) -> void:
		base.draw(canvas, rect)
		# Gold foil: one fine line just inside the edge, like the gilt rim of a greeting card.
		var foil := StyleBoxFlat.new()
		foil.draw_center = false
		foil.border_color = FOIL
		foil.set_border_width_all(2)
		foil.set_corner_radius_all(maxi(4, base.corner_radius_top_left - 7))
		foil.anti_aliasing = true
		foil.draw(canvas, rect.grow(-7.0))
		_snow(canvas, rect)

	# Snow resting on the top edge: soft lumps above, a few drips hanging over the front.
	func _snow(canvas: RID, rect: Rect2) -> void:
		var inset := float(base.corner_radius_top_left) * 0.55
		var left := rect.position.x + inset
		var right := rect.end.x - inset
		var top := rect.position.y
		if right - left < 40.0:
			return
		var top_edge := PackedVector2Array()
		var bottom_edge := PackedVector2Array()
		var count := maxi(8, int((right - left) / 9.0))
		for i in range(count + 1):
			var t := float(i) / count
			var x := lerpf(left, right, t)
			# Lumps: two waves so the drift never looks machine-made; thinner toward both ends.
			var taper := sin(PI * t)
			var lump := 6.0 + 6.0 * absf(sin(x * 0.045)) + 3.0 * absf(sin(x * 0.11 + 1.3))
			top_edge.append(Vector2(x, top - lump * (0.45 + 0.55 * taper)))
			var drip := 0.0
			var phase := fposmod(x * 0.021 + 0.4, 1.0)
			if phase < 0.18 and taper > 0.3:
				drip = 9.0 * sin(phase / 0.18 * PI)
			bottom_edge.append(Vector2(x, top + 5.0 + 3.0 * taper + drip * 1.4))
		bottom_edge.reverse()
		var shade := PackedVector2Array()
		for point in bottom_edge:
			shade.append(point + Vector2(0, 2.5))
		var body := top_edge.duplicate()
		body.append_array(bottom_edge)
		var under := top_edge.duplicate()
		under.append_array(shade)
		RenderingServer.canvas_item_add_polygon(canvas, under, PackedColorArray([SNOW_SHADE]))
		RenderingServer.canvas_item_add_polygon(canvas, body, PackedColorArray([SNOW]))
		Shapes.sparkle(canvas, Vector2(right - 18.0, top + 22.0), 6.0, Color("#fff1d2cc"))
		Shapes.sparkle(canvas, Vector2(left + 14.0, rect.end.y - 18.0), 4.0, Color("#ffd29999"))


class Wrap extends StyleBox:
	var base: StyleBoxFlat
	var wrapped := false

	func _init(body: StyleBoxFlat, gift_wrap: bool) -> void:
		base = body
		wrapped = gift_wrap
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			set_content_margin(side, body.get_content_margin(side))

	func _draw(canvas: RID, rect: Rect2) -> void:
		base.draw(canvas, rect)
		var face := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - base.border_width_bottom))
		var radius := float(base.corner_radius_top_left)
		if face.size.y < 12.0 or face.size.x < radius * 2.0 + 4.0:
			return
		if wrapped:
			# Gift wrap: soft diagonal stripes, clipped to the rounded face.
			var outline := Shapes.rounded(face, radius)
			var stripe_color := Color(1, 1, 1, 0.09)
			var x := face.position.x - face.size.y
			while x < face.end.x:
				var band := PackedVector2Array([Vector2(x, face.end.y), Vector2(x + 11.0, face.end.y),
					Vector2(x + 11.0 + face.size.y, face.position.y), Vector2(x + face.size.y, face.position.y)])
				for piece in Geometry2D.intersect_polygons(band, outline):
					RenderingServer.canvas_item_add_polygon(canvas, piece, PackedColorArray([stripe_color]))
				x += 28.0
			# A gold ribbon edge where the face meets the lip.
			RenderingServer.canvas_item_add_line(canvas, Vector2(face.position.x + radius * 0.6, face.end.y - 1.5),
				Vector2(face.end.x - radius * 0.6, face.end.y - 1.5), Color("#ffd299d0"), 3.0, true)
		# Top gloss: light catching the upper edge.
		RenderingServer.canvas_item_add_line(canvas, Vector2(face.position.x + radius, face.position.y + 3.0),
			Vector2(face.end.x - radius, face.position.y + 3.0), Color(1, 1, 1, 0.22), 2.0, true)
