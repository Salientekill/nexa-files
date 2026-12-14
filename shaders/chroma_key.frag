#include <flutter/runtime_effect.glsl>

// Mesma conta do ChromaKey do pro_video_editor, para a prévia bater com o vídeo exportado.
// shortcut: sem a média 3x3 nem chave cinza/branca; copiar também se um dia houver fundo branco na tela de ajuste.
uniform vec2 uSize;
uniform vec3 uKey;
uniform float uSimilarity;
uniform float uSmoothness;
uniform float uSpill;
uniform sampler2D uImage;

out vec4 fragColor;

vec2 chroma(vec3 c) {
  return vec2(dot(c, vec3(-0.168736, -0.331264, 0.5)), dot(c, vec3(0.5, -0.418688, -0.081312)));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 src = texture(uImage, uv);
  vec3 c = src.rgb / max(src.a, 0.001);
  vec2 key = chroma(uKey);
  vec2 cc = chroma(c);
  float alpha = smoothstep(uSimilarity, uSimilarity + max(uSmoothness, 0.001), distance(cc, key));
  // Tira o reflexo da cor do fundo sem mudar o brilho.
  vec2 dir = normalize(key);
  vec2 clean = cc - dir * max(dot(cc, dir), 0.0) * uSpill;
  float y = dot(c, vec3(0.299, 0.587, 0.114));
  vec3 rgb = vec3(y + 1.402 * clean.y, y - 0.344136 * clean.x - 0.714136 * clean.y, y + 1.772 * clean.x);
  fragColor = vec4(clamp(rgb, 0.0, 1.0) * alpha, alpha) * src.a;
}
