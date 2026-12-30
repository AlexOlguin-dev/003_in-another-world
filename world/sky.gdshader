shader_type sky;

uniform vec3 high_sky : source_color = vec3(0.19, 0.58, 0.81);
uniform vec3 horizon : source_color = vec3(1.0, 0.90, 0.70);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.85);
uniform vec3 cloud_shade : source_color = vec3(0.86, 0.88, 0.89);

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 seeds = dot(cell, vec2(31.0, 73.0)) + vec4(0.0, 31.0, 73.0, 104.0);
	vec4 corners = fract(sin(seeds) * 1647.37);
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, high_sky, smoothstep(0.0, 0.71, pow(h, 0.65)));
	vec2 p = EYEDIR.xz * 1.7 / max(h, 0.08);
	float clouds = noise(p) * 0.62 + noise(p * 3.0) * 0.26 + noise(p * 8.0) * 0.12;
	vec3 light = mix(cloud_shade, cloud_light, step(0.57, clouds));
	COLOR = mix(color, light, step(0.48, clouds) * smoothstep(0.02, 0.19, h));
}
