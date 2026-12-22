shader_type spatial;
render_mode unshaded;
// Lentes do semaforo: INSTANCE_CUSTOM = (defasagem, 1 se controla rua leste-oeste, cor 0 verde / 1 amarelo / 2 vermelho)
global uniform float relogio;
varying vec4 cd;
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
	float t = mod(relogio + cd.x * 18.0 + cd.y * 9.0, 18.0);
	int est = t < 6.5 ? 0 : (t < 8.5 ? 1 : 2);
	int cor = int(cd.z + 0.5);
	vec3 c = cor == 0 ? vec3(0.05, 1.0, 0.35) : (cor == 1 ? vec3(1.0, 0.7, 0.05) : vec3(1.0, 0.08, 0.05));
	ALBEDO = est == cor ? c * 2.2 : c * 0.05;
}
