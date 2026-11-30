shader_type canvas_item;
// Cor do jogador no uniforme do comandante. `mask` (mesma grade do sprite) marca o tecido do uniforme:
// esses pixels trocam o verde-oliva pela cor do jogador, mantendo a sombra/luz do desenho.
// Pele, botas e arma ficam como estão. A luz do jogo (mapa de relevo) continua valendo.
uniform sampler2D mask : filter_nearest;
uniform vec4 team : source_color = vec4(0.35, 0.78, 1.0, 1.0);
uniform float amount = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float m = texture(mask, UV).r * amount;
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 tinted = team.rgb * clamp(0.15 + lum * 2.4, 0.0, 1.3);
	COLOR = vec4(mix(c.rgb, tinted, m), c.a) * COLOR;
}
