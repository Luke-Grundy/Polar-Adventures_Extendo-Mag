shader_type spatial;
render_mode depth_prepass_alpha, depth_draw_opaque;
render_mode skip_vertex_transform, world_vertex_coords;

varying vec3 instance_origin;

uniform vec4 albedo : source_color;
uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_enable;
uniform float size : hint_range(0.0f, 10.0f) = 1.0f;

uniform float wrap : hint_range(-2.0f, 2.0f) = 0.0f;
uniform float steepness : hint_range(1.0f, 8.0f) = 1.0f;
uniform int cuts : hint_range(1, 8) = 3;


void vertex() {
    mat4 identity = MODELVIEW_MATRIX;
	instance_origin = MODELVIEW_MATRIX[3].xyz;

    identity[0][0] = size;
    identity[0][1] = 0.0;
    identity[0][2] = 0.0;

    identity[1][0] = 0.0;
    identity[1][1] = size;
    identity[1][2] = 0.0;

    identity[2][0] = 0.0;
    identity[2][1] = 0.0;
    identity[2][2] = 1.0;

    VERTEX = (identity * vec4(VERTEX, 1.0)).xyz;
	NORMAL = MODELVIEW_NORMAL_MATRIX[1];
}

void fragment(){
	vec2 base_uv = UV;
	LIGHT_VERTEX = instance_origin;

	vec4 albedo_tex = texture(texture_albedo, base_uv);
	ALBEDO = albedo.rgb * albedo_tex.rgb;
	ALPHA *= albedo.a * albedo_tex.a;

}

void light(){

float attenuation = ATTENUATION;
float NdotL = dot(NORMAL, LIGHT);
float diffuse_amount = NdotL + (attenuation - 1.0) + wrap;

diffuse_amount *= steepness;

float cuts_inv = 1.0f / float(cuts);
float diffuse_stepped = clamp(diffuse_amount + mod(1.0f - diffuse_amount, cuts_inv), 0.0f, 1.0f);

// Apply diffuse result
vec3 diffuse = ALBEDO.rgb * LIGHT_COLOR / PI;
diffuse *= diffuse_stepped;
DIFFUSE_LIGHT += diffuse;
}
