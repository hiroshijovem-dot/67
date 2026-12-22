shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Mancha de luz no chao (postes e farois), so aparece a noite.
global uniform float noite;
uniform float forca = 1.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 1.8);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * a * noite * forca;
}
