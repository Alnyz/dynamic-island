#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float topAlpha;
    float endAlpha;
};
layout(binding = 1) uniform sampler2D source;

// A theme's picture, as see-through as the island. The stops are those of the island's own glass gradient.
void main() {
    float a = mix(topAlpha, endAlpha, clamp((qt_TexCoord0.y - 0.14) / 0.56, 0.0, 1.0));
    fragColor = texture(source, qt_TexCoord0) * a * qt_Opacity;
}
