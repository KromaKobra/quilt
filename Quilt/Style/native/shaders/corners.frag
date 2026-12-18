#version 440

// How far outside the corner's arc this pixel is: 0 inside, 1 outside, and
// between the two along the edge. The blend mode erases by that much.

layout(location = 0) in vec3 vArc;
layout(location = 0) out vec4 fragColor;

void main()
{
    float d = length(vArc.xy) - vArc.z;
    fragColor = vec4(clamp(0.5 + d / max(fwidth(d), 1e-4), 0.0, 1.0));
}
