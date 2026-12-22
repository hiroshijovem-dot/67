shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 cor : source_color = vec3(1.0, 0.7, 0.1);
void fragment() {
	float y = UV.y;
	float l = 0.55 + 0.45 * step(0.5, fract(UV.x * 10.0 + TIME * 0.35 + y * 0.6));
	ALBEDO = cor * pow(y, 1.6) * l * 1.15;
}
