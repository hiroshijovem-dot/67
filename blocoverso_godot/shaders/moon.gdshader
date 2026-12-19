shader_type spatial;
// sem neblina (o ceu e escuro e a neblina apagaria a lua), sem sombra, dos dois lados
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

uniform sampler2D tex : source_color, filter_nearest;
uniform float alfa = 1.0;

void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a * alfa;
}
