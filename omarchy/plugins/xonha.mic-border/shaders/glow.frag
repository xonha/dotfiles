#version 440
// Rebuild after editing (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" -o glow.frag.qsb glow.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec4 tint;
  vec2 stripSize;
  vec2 screenSize;
  vec2 origin;
  float thickness;
  float phase;
  float level;
};

const float TAU = 6.28318530718;

void main() {
  // Work in screen coordinates, so the three strips meet without a seam.
  vec2 p = origin + qt_TexCoord0 * stripSize;
  float d = min(min(p.x, screenSize.x - p.x), screenSize.y - p.y);

  // Whole turns only: the glow has to join up with itself.
  vec2 c = p / screenSize * 2.0 - 1.0;
  float turn = atan(c.y, c.x) / TAU;
  float comet = pow(0.5 + 0.5 * cos(TAU * (2.0 * turn - 2.0 * phase)), 3.0);
  float ripple = 0.5 + 0.5 * sin(TAU * (5.0 * turn + phase));

  // A solid line that does not pulse, plus a glow that travels. The microphone level
  // thickens the line and pushes the glow inwards, along the whole border.
  float edge = 3.0 + 9.0 * level;
  float line = 1.0 - smoothstep(edge, edge + 1.5, d);
  float reach = 4.0 + 5.0 * comet + 1.5 * ripple + 26.0 * level;
  float glow = exp(-d / reach) * (0.35 + 0.45 * comet + 0.5 * level * (1.0 - 0.6 * comet));
  glow *= 1.0 - smoothstep(thickness * 0.5, thickness, d);

  // Full strength up to the middle of the screen, then gone by the top.
  float fade = smoothstep(0.0, 0.5, p.y / screenSize.y);

  float alpha = clamp(max(line * 0.95, glow), 0.0, 1.0) * fade;
  fragColor = vec4(tint.rgb * alpha, alpha) * qt_Opacity;
}
