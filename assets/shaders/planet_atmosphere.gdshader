shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec4 atmosphere_color : source_color = vec4(0.35, 0.62, 0.95, 0.6);
uniform float rim_power = 3.4;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, rim_power);
	ALBEDO = atmosphere_color.rgb * (0.45 + 0.55 * fresnel);
	ALPHA = clamp(fresnel * atmosphere_color.a, 0.0, 1.0);
}
