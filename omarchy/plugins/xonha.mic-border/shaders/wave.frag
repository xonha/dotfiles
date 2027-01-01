#version 440
// Rebuild after editing (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" -o wave.frag.qsb wave.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec4 tint;
  vec2 size;
  float depth;
  float phase;
  float side; // -1 left edge, 0 middle of the screen, 1 right edge
};

const float TURN = 6.28318530718;

// How much of a layer covers the pixel: u runs -1..1 along the wave and y is the
// distance from its base in pixels, negative on the lower half of the middle one.
// Speeds are whole turns per phase, so the loop has no seam.
float layer(float u, float y, float waves, float offset, float speed, float scale) {
  float s = 0.65 * sin(TURN * (waves * u * 0.5 + offset + speed * phase))
          + 0.35 * sin(TURN * (waves * u * 0.85 + offset * 2.0 - (speed + 1.0) * phase));
  float envelope = pow(0.5 + 0.5 * cos(0.5 * TURN * u), 1.2);
  // In the middle the wave swings to both sides of the base. On an edge it only
  // has one side to go, so the swing makes the hump deeper and shallower.
  float swing = side == 0.0 ? pow(max(s * sign(y), 0.0), 1.4) : pow(0.5 + 0.5 * s, 1.4);
  float curve = depth * scale * envelope * swing;
  float d = abs(y);
  // Lighter towards the curve, which keeps a crisp round outline.
  float fill = mix(1.0, 0.55, clamp(d / max(curve, 0.001), 0.0, 1.0));
  return fill * smoothstep(-0.75, 0.75, curve - d) * smoothstep(0.0, 2.0, curve);
}

void over(inout vec4 color, vec3 rgb, float alpha) {
  color = vec4(rgb * alpha, alpha) + color * (1.0 - alpha);
}

void main() {
  vec2 p = qt_TexCoord0;
  float u = (side == 0.0 ? p.x : p.y) * 2.0 - 1.0;
  float y = side == 0.0 ? (0.5 - p.y) * size.y
                        : (side < 0.0 ? p.x : 1.0 - p.x) * size.x;

  vec4 color = vec4(0.0);
  over(color, tint.rgb * 0.70, 0.60 * layer(u, y, 4.0, 0.50, 1.0, 0.85));
  over(color, mix(tint.rgb, vec3(1.0), 0.30), 0.50 * layer(u, y, 5.0, 0.20, -3.0, 0.65));
  over(color, tint.rgb, 0.80 * layer(u, y, 3.0, 0.00, 2.0, 1.00));
  fragColor = color * qt_Opacity;
}
