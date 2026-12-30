shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 turf : source_color = vec3(0.38, 0.59, 0.29);
uniform vec3 sunlit : source_color = vec3(0.66, 0.72, 0.31);
uniform vec3 loam : source_color = vec3(0.79, 0.62, 0.41);
uniform vec3 moss : source_color = vec3(0.25, 0.48, 0.33);
varying vec2 ground;

float speck(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	vec2 pixel = floor(ground * 12.0);
	float grain = speck(pixel);
	float clusters = speck(floor(pixel / 5.0));
	vec3 meadow = mix(turf, sunlit, UV.y * 0.77);
	meadow = mix(meadow, moss, smoothstep(0.0, 14.0, ground.x) * 0.52);
	float edge = UV.x + (clusters - 0.5) * 0.4 + (grain - 0.5) * 0.23;
	vec3 earth = mix(loam * 1.14, loam * 0.76, smoothstep(0.73, 1.48, edge));
	float path = 1.0 - smoothstep(1.15, 1.59, edge);
	vec3 base = mix(meadow, earth, path);
	float fleck = step(0.967, grain) * 0.19 - step(grain, 0.08) * 0.12;
	ALBEDO = base * (0.91 + clusters * 0.17 + fleck);
	ROUGHNESS = 1.0;
}
