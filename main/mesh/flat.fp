#version 140

in mediump vec3 var_normal;

out vec4 out_fragColor;

uniform fs_uniforms
{
    mediump vec4 tint;
};

void main()
{
    // The camera is fixed, so a constant view-space light direction works.
    vec3 light_dir = normalize(vec3(0.35, 0.6, 0.75));
    float diffuse = max(dot(normalize(var_normal), light_dir), 0.0);
    out_fragColor = vec4(tint.rgb * (0.55 + 0.5 * diffuse), 1.0);
}
