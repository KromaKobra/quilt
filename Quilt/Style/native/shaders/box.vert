#version 440

// Every Box parameter arrives per vertex (all four of a box's vertices carry
// the same values), so boxes need no uniforms of their own and the scene
// graph can draw many of them in one call. See quiltbox.cpp. Location 7 is
// left free: the batchable variant of this shader takes it for _qt_order.
// Sixteen inputs in all: the most every graphics API guarantees.

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec4 aLocal;        // position from the box's centre; half width, half height
layout(location = 2) in vec4 aShape;        // gradient angle (radians), border width
layout(location = 3) in vec4 aRadii;        // top left, top right, bottom right, bottom left
layout(location = 4) in vec4 aFill;
layout(location = 5) in vec4 aFill2;
layout(location = 6) in vec4 aBorder;
layout(location = 8) in vec4 aRaiseA;       // x, y, sigma, spread
layout(location = 9) in vec4 aRaiseAColor;
layout(location = 10) in vec4 aRaiseB;
layout(location = 11) in vec4 aRaiseBColor;
layout(location = 12) in vec4 aInsetA;
layout(location = 13) in vec4 aInsetAColor;
layout(location = 14) in vec4 aInsetB;
layout(location = 15) in vec4 aInsetBColor;

layout(location = 0) out vec4 vLocal;
layout(location = 1) flat out vec4 vShape;  // gradient direction x, y; border width
layout(location = 2) flat out vec4 vRadii;
layout(location = 3) flat out vec4 vFill;
layout(location = 4) flat out vec4 vFill2;
layout(location = 5) flat out vec4 vBorder;
layout(location = 6) flat out vec4 vRaiseA;
layout(location = 7) flat out vec4 vRaiseAColor;
layout(location = 8) flat out vec4 vRaiseB;
layout(location = 9) flat out vec4 vRaiseBColor;
layout(location = 10) flat out vec4 vInsetA;
layout(location = 11) flat out vec4 vInsetAColor;
layout(location = 12) flat out vec4 vInsetB;
layout(location = 13) flat out vec4 vInsetBColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};

out gl_PerVertex { vec4 gl_Position; };

vec4 premultiply(vec4 c) { return vec4(c.rgb * c.a, c.a); }

void main()
{
    vLocal = aLocal;
    vShape = vec4(sin(aShape.x), -cos(aShape.x), aShape.y, 0.0);
    vRadii = aRadii;
    vFill = premultiply(aFill);
    vFill2 = premultiply(aFill2);
    vBorder = premultiply(aBorder);
    vRaiseA = aRaiseA;
    vRaiseAColor = premultiply(aRaiseAColor);
    vRaiseB = aRaiseB;
    vRaiseBColor = premultiply(aRaiseBColor);
    vInsetA = aInsetA;
    vInsetAColor = premultiply(aInsetAColor);
    vInsetB = aInsetB;
    vInsetBColor = premultiply(aInsetBColor);
    gl_Position = qt_Matrix * qt_Vertex;
}
