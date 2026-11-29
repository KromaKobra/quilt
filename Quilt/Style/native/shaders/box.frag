#version 440

// A rounded box with a gradient fill, a border, two outer and two inner soft
// shadows, drawn from its signed distance field. The same formulas, on the
// CPU, are in quiltboxpaint.h: keep the two in step.

layout(location = 0) in vec4 vLocal;
layout(location = 1) flat in vec4 vShape;
layout(location = 2) flat in vec4 vRadii;
layout(location = 3) flat in vec4 vFill;
layout(location = 4) flat in vec4 vFill2;
layout(location = 5) flat in vec4 vBorder;
layout(location = 6) flat in vec4 vRaiseA;
layout(location = 7) flat in vec4 vRaiseAColor;
layout(location = 8) flat in vec4 vRaiseB;
layout(location = 9) flat in vec4 vRaiseBColor;
layout(location = 10) flat in vec4 vInsetA;
layout(location = 11) flat in vec4 vInsetAColor;
layout(location = 12) flat in vec4 vInsetB;
layout(location = 13) flat in vec4 vInsetBColor;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};

// Signed distance to a box of half-size b with corner radii r (top left, top
// right, bottom right, bottom left; y grows downwards), grown by `grow`.
float sdBox(vec2 p, vec2 b, vec4 r, float grow)
{
    b = max(b + grow, vec2(0.0));
    float c = p.x > 0.0 ? (p.y > 0.0 ? r.z : r.y) : (p.y > 0.0 ? r.w : r.x);
    c = min(max(c + grow, 0.0), min(b.x, b.y));
    vec2 q = abs(p) - b + c;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - c;
}

float erfApprox(float x)
{
    float y = x * (1.1283792 + 0.1009 * x * x);
    return tanh(clamp(y, -10.0, 10.0));
}

float outerShadow(vec2 p, vec2 b, vec4 r, vec4 s)
{
    float k = 1.0 / (max(s.z, 1e-3) * 1.4142136);
    float d = sdBox(p - s.xy, b, r, s.w);
    float peak = erfApprox((b.x + s.w) * k) * erfApprox((b.y + s.w) * k);
    return (0.5 - 0.5 * erfApprox(d * k)) * max(peak, 0.0);
}

float innerShadow(vec2 p, vec2 b, vec4 r, vec4 s)
{
    float d = sdBox(p - s.xy, b, r, -s.w);
    return 0.5 + 0.5 * erfApprox(d / (max(s.z, 1e-3) * 1.4142136));
}

vec4 over(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }

void main()
{
    vec2 p = vLocal.xy;
    vec2 b = vLocal.zw;
    vec4 r = vRadii;
    float d = sdBox(p, b, r, 0.0);
    float aa = max(fwidth(d), 1e-4);
    float cov = clamp(0.5 - d / aa, 0.0, 1.0);

    vec4 col = vec4(0.0);
    if (vRaiseBColor.a > 0.0)
        col = vRaiseBColor * (outerShadow(p, b, r, vRaiseB) * (1.0 - cov));
    if (vRaiseAColor.a > 0.0)
        col = over(vRaiseAColor * (outerShadow(p, b, r, vRaiseA) * (1.0 - cov)), col);

    float t = clamp(dot(p / max(b, vec2(1e-4)), vShape.xy) * 0.5 + 0.5, 0.0, 1.0);
    col = over(mix(vFill, vFill2, t) * cov, col);

    if (vInsetBColor.a > 0.0)
        col = over(vInsetBColor * (innerShadow(p, b, r, vInsetB) * cov), col);
    if (vInsetAColor.a > 0.0)
        col = over(vInsetAColor * (innerShadow(p, b, r, vInsetA) * cov), col);

    if (vShape.z > 0.0) {
        float inside = clamp(0.5 - (d + vShape.z) / aa, 0.0, 1.0);
        col = over(vBorder * (cov - inside), col);
    }
    fragColor = col * qt_Opacity;
}
