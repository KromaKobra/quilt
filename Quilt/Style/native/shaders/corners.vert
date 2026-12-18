#version 440

// The four corner squares of WindowCorners. See quiltcorners.cpp.

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec3 aArc;      // offset from the arc's centre; its radius

layout(location = 0) out vec3 vArc;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
};

out gl_PerVertex { vec4 gl_Position; };

void main()
{
    vArc = aArc;
    gl_Position = qt_Matrix * qt_Vertex;
}
