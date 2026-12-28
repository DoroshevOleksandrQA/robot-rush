shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D water_tex : source_color, repeat_enable;
uniform vec2 scroll = vec2(0.012, 0.004);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flow = world_pos.xz * 0.04 + TIME * scroll;
	vec3 col = texture(water_tex, flow).rgb;
	vec3 col2 = texture(water_tex, flow * 1.7 + vec2(0.2, TIME * 0.003)).rgb;
	ALBEDO = mix(col, col2, 0.35) * vec3(0.75, 0.95, 1.05);
	ROUGHNESS = 0.62;
}
