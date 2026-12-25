class_name SheetFrames
extends RefCounted
## Builds SpriteFrames from a sprite sheet and an animation table, so each
## animal only declares its table. Must match the layout written by
## assets/placeholder/generate_wildlife.py.


## table: name -> [row, first column, frame count, frames per second, loops].
## `row_offset` is added to every row (e.g. to pick a bird or fish species).
static func build(sheet: Texture2D, cell: Vector2i, table: Dictionary, row_offset: int = 0) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for animation_name: StringName in table:
		var info: Array = table[animation_name]
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, info[3])
		frames.set_animation_loop(animation_name, info[4])
		for index: int in info[2]:
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(Vector2((info[1] + index) * cell.x, (info[0] + row_offset) * cell.y), cell)
			frames.add_frame(animation_name, frame)
	return frames
