#version 440
// Rebuild after editing (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" -o peak.frag.qsb peak.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec4 tint;
  vec2 size;
  float depth;
  float level;
  float phase;
  float mirrored;
};

const float PI = 3.14159265359;

void main() {
  // x is the distance from the screen edge, t runs -1..1 along it.
  float x = mix(qt_TexCoord0.x, 1.0 - qt_TexCoord0.x, mirrored) * size.x;
  float t = qt_TexCoord0.y * 2.0 - 1.0;

  // A rounded bell while quiet that turns into a needle as the level grows. Both
  // leave the edge smoothly at the ends.
  float bell = 0.5 + 0.5 * cos(PI * t);
  float needle = exp((0.03 - sqrt(t * t + 0.0009)) / 0.13);
  float curve = depth * mix(pow(bell, 1.5), needle, level);

  // Densest at the screen edge and clear by the curve, with no outline.
  float fade = pow(1.0 - clamp(x / max(curve, 0.001), 0.0, 1.0), 1.4);
  float shimmer = 0.92 + 0.08 * cos(2.0 * PI * (abs(t) * 1.5 - 2.0 * phase));
  float ends = smoothstep(0.0, 0.35, bell);

  float alpha = 0.95 * fade * shimmer * ends;
  fragColor = vec4(tint.rgb * alpha, alpha) * qt_Opacity;
}
