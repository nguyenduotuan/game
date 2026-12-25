shader_type canvas_item;

// Darkens whatever is drawn behind the UI. The ColorRect it is applied to
// only supplies the area; the screen itself is left sharp.
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float darkness: hint_range(0.0, 1.0) = 0.45;

void fragment() {
	COLOR = vec4(texture(screen_texture, SCREEN_UV).rgb * (1.0 - darkness), 1.0);
}
