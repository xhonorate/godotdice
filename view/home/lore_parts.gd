extends RefCounted
## What the lore's two pages at home share (December 15, 2026; docs/LORE.md section 8): a delver's
## Memory on their dossier (delvers_page.gd) and a mine's found line under its band in the Bestiary
## (bestiary_page.gd) both show what is still to find as a quiet line of words and a dashed rule.

## The quiet tone of a line not found yet, and of its place's name.
const UNFOUND := Color("5d6887")
## What a found line was written on, over its words: a muted gold.
const WRITTEN_ON := Color("c9b77f")

static func blank(parent: Node, words: String, size: int) -> HBoxContainer:
	## A line not found yet: what stands in its place, then a dashed rule to the row's end.
	var row := DeepUi.hbox(parent, int(DeepUi.pt(7)) if DeepUi.phone else 13)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.label(row, words, size, UNFOUND)
	said.name = "Blank"
	said.add_theme_font_override("font", DeepUi.semibold_font())
	row.add_child(Dashes.new())
	return row

class Dashes extends Control:
	## The dashed rule after a line not found yet: as long as its row leaves it.
	func _init() -> void:
		name = "Dashes"
		custom_minimum_size = Vector2(DeepUi.pt(12) if DeepUi.phone else 24.0, DeepUi.pt(2) if DeepUi.phone else 2.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var thick: float = DeepUi.pt(1.2) if DeepUi.phone else 2.0
		draw_dashed_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), DeepUi.LINE, thick, thick * 3.5)
