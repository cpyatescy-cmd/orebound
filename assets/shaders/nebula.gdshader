shader_type canvas_item;
render_mode unshaded;

// Procedural nebula. `noise_tex` is a runtime NoiseTexture2D, so the project
// needs no image assets. Two noise octaves form the clouds, a radial falloff
// keeps the frame edges clean and a soft diagonal band suggests the galactic
// plane.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 tint_a : source_color = vec4(0.05, 0.07, 0.16, 1.0);
uniform vec4 tint_b : source_color = vec4(0.3, 0.12, 0.36, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.5;
uniform float detail : hint_range(0.5, 6.0) = 2.2;
uniform vec2 drift = vec2(0.0);

void fragment() {
	vec2 uv = UV * detail + drift;
	float base = texture(noise_tex, uv).r;
	float wide = texture(noise_tex, uv * 0.45 + vec2(0.37, 0.71)).r;
	float clouds = smoothstep(0.38, 0.88, base * 0.65 + wide * 0.55);
	vec2 radial_uv = (UV - vec2(0.5)) * vec2(1.25, 1.0);
	float radial = 1.0 - smoothstep(0.16, 0.78, length(radial_uv));
	float axis = UV.x * 0.35 + UV.y * 0.65;
	float band = exp(-pow((axis - 0.55) * 2.2, 2.0));
	vec3 colour = mix(tint_a.rgb, tint_b.rgb, smoothstep(0.1, 0.95, wide));
	COLOR = vec4(colour, clouds * radial * density * (0.45 + 0.55 * band));
}
