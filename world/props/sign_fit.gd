class_name SignFit
## Shrinks a Label3D's font until its text fits a sign board (metres), so sign
## text never runs past the edge of its board or into another line.

static func fit(l: Label3D, max_w: float, max_h: float) -> Label3D:
	var font: Font = l.font if l.font else ThemeDB.fallback_font
	while l.font_size > 6:
		var size := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size) * l.pixel_size
		size += Vector2.ONE * l.outline_size * 2.0 * l.pixel_size
		if size.x <= max_w and size.y <= max_h:
			break
		l.font_size -= 2
	l.set_meta("fit", Vector2(max_w, max_h))
	return l


## Re-fit after changing the text (keeps the box remembered by fit()).
static func set_text(l: Label3D, text: String, start_size: int) -> void:
	l.text = text
	l.font_size = start_size
	var box: Vector2 = l.get_meta("fit", Vector2(99, 99))
	fit(l, box.x, box.y)
