// Relief : teinte selon l'altitude et la pente, sans texture. Volontairement minimal : sur
// puce graphique intégrée, le nuanceur du relief est le premier poste de dépense (payé au pixel).
shader_type spatial;

uniform float altitude_centre = 2000.0;
uniform float limite_foret = 1900.0;
uniform float limite_neige = 2300.0;

varying float altitude;
varying vec3 normale_monde;

void vertex() {
	altitude = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y + altitude_centre;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float pente = 1.0 - normale_monde.y;
	vec3 foret = vec3(0.13, 0.22, 0.12);
	vec3 alpage = vec3(0.36, 0.42, 0.24);
	vec3 neige = vec3(0.92, 0.94, 0.97);
	vec3 roche = vec3(0.36, 0.34, 0.33);
	vec3 teinte = mix(foret, alpage, smoothstep(limite_foret - 150.0, limite_foret + 100.0, altitude));
	teinte = mix(teinte, neige, smoothstep(limite_neige - 200.0, limite_neige + 150.0, altitude));
	teinte = mix(teinte, roche, smoothstep(0.22, 0.42, pente));
	ALBEDO = teinte;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
