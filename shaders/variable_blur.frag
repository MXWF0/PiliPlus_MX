#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

// Mandatory engine-injected first uniform: backdrop snapshot texture size (physical px).
uniform vec2 u_size;        // float index 0, 1
// Custom uniforms passed from Dart:
uniform float u_top_px;     // float index 2: top edge of the toolbar region in physical px
uniform float u_bottom_px;  // float index 3: bottom edge of the toolbar region in physical px
uniform float u_max_radius; // float index 4: max blur radius at top edge in physical px
uniform float u_feather_px; // float index 5: optional fade band below the toolbar

// Mandatory engine-injected first sampler: backdrop snapshot texture.
uniform sampler2D u_texture;

out vec4 frag_color;

const float TWO_PI = 6.28318530;
const float INV_WEIGHT = 0.134016019; // includes the center tap

// Interleaved Gradient Noise (IGN): cheap, high-frequency blue-noise-like rotation jitter
// to break up radial banding without visible grain at 120Hz.
float ign(vec2 p) {
  return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

vec2 toSampleUv(vec2 px, vec2 invSize) {
  vec2 halfTexel = 0.5 * invSize;
  vec2 uv = clamp(px * invSize, halfTexel, vec2(1.0) - halfTexel);
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return uv;
}

vec4 weightedTap(vec2 center, vec2 invSize, mat2 transform, vec3 tap) {
  return texture(u_texture, toSampleUv(center + transform * tap.xy, invSize)) * tap.z;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 invSize = 1.0 / max(u_size, vec2(1.0));

  float span = max(u_bottom_px - u_top_px, 1.0);
  // Local vertical coordinate inside toolbar: 0.0 at top edge, 1.0 at bottom edge.
  float v = clamp((fragCoord.y - u_top_px) / span, 0.0, 1.0);
  // Reverse so blur ramps smoothly from 0 at bottom to max at top.
  float t = 1.0 - v;
  // Full blur across top status bar band (v <= 0.08 -> t >= 0.92), smooth easing down to zero at bottom.
  float s = smoothstep(0.03, 0.92, t);
  if (u_feather_px > 0.0) {
    // Retain some diffusion under small text, while varying the radius
    // through the whole toolbar, not just the last few pixels.
    float edge = smoothstep(0.0, u_feather_px * 1.65, u_bottom_px - fragCoord.y);
    s = mix(s, edge, .52);
  }
  float blurFactor = s * (0.35 + 0.65 * s);
  float radius = u_max_radius * blurFactor;

  vec2 centerUv = toSampleUv(fragCoord, invSize);
  vec4 acc = texture(u_texture, centerUv);

  // Near the bottom edge, the unblurred center tap is enough.
  if (radius >= 0.35) {
    float angleOffset = ign(fragCoord) * TWO_PI;
    vec2 axis = radius * vec2(cos(angleOffset), sin(angleOffset));
    mat2 transform = mat2(axis, vec2(-axis.y, axis.x));

    // The 16 unit-radius spiral samples use precomputed offsets and weights.
    // Constant arguments let all backends fold the kernel without array indexing.
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.064059436, 0.164761612, 0.933560041));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.274582541, -0.135478516, 0.813629643));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.379530476, -0.110483562, 0.709106182));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.242823587, 0.399733293, 0.618010396));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.103145073, -0.520202935, 0.538617289));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.472561545, 0.347038307, 0.469423469));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.633649956, 0.068831194, 0.409118677));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.451946134, -0.514290474, 0.356560981));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.015060855, 0.728713367, 0.310755143));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.532129602, -0.557304304, 0.270833781));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.808281913, 0.054132700, 0.236040943));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.662005377, 0.529621450, 0.205717790));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.135938901, -0.873367400, 0.179290121));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.508925808, 0.764685898, 0.156257499));
    acc += weightedTap(fragCoord, invSize, transform, vec3(-0.924243724, -0.228086689, 0.136183778));
    acc += weightedTap(fragCoord, invSize, transform, vec3(0.863911618, -0.471600167, 0.118688840));
    acc *= INV_WEIGHT;
  }

  frag_color = acc;
}
