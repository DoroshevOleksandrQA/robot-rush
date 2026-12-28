shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D surface_tex : source_color, repeat_enable;
uniform float markings = 1.0;
uniform vec4 line_color : source_color = vec4(0.78, 0.64, 0.16, 1.0);
uniform vec2 uv_scale = vec2(0.16, 0.16);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 col = texture(surface_tex, uv).rgb;
	float grit = texture(surface_tex, uv * 0.41 + vec2(0.17, 0.08)).r;
	col *= 0.84 + grit * 0.26;
	if (markings > 0.5 && world_normal.y > 0.65) {
		float edge = min(abs(world_pos.x + 6.05), abs(world_pos.x - 6.05));
		if (edge < 0.1) {
			col = mix(col, line_color.rgb * 0.72, 0.88);
		}
		float dash = fract(-world_pos.z * 0.065);
		if (abs(world_pos.x) < 0.08 && dash > 0.42) {
			col = mix(col, line_color.rgb, 0.8);
		}
		float arrow = fract((-world_pos.z + 6.0) / 36.0);
		if (arrow > 0.9 && arrow < 0.97 && abs(world_pos.x) > 0.22 && abs(world_pos.x) < 0.7) {
			col = mix(col, vec3(0.9, 0.9, 0.86), 0.72);
		}
		// worn pedestrian bars near the start
		if (world_pos.z > -8.0 && world_pos.z < -4.0 && abs(world_pos.x) < 5.0) {
			float bar = fract(world_pos.z * 1.3);
			if (bar > 0.45) {
				col = mix(col, vec3(0.86, 0.86, 0.82), 0.55);
			}
		}
	}
	if (world_normal.y < 0.45) {
		col *= 0.68;
	}
	ALBEDO = col;
	ROUGHNESS = 0.93;
}
