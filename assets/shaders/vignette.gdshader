shader_type canvas_item;
render_mode unshaded;

// Soft cinema vignette. Drawn by a full-rect ColorRect on a CanvasLayer above
// the flight view and below the HUD.

uniform float strength : hint_range(0.0, 1.0) = 0.45;
uniform float softness : hint_range(0.05, 1.0) = 0.6;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.2, 1.0);
	float edge = smoothstep(0.55 - softness * 0.42, 0.98, length(centered));
	COLOR = vec4(tint.rgb, edge * strength);
}
