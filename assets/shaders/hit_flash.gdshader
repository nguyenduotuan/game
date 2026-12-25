shader_type canvas_item;
// Turns the sprite white for a moment when it is hit. `flash` 0 = normal, 1 = solid white.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a);
}
