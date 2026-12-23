#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 sourceSize;
uniform vec2 origin;
uniform vec2 extent;
uniform vec2 radii;
uniform float pixelRatio;
uniform float dark;
uniform float lift;
uniform vec2 contact;
uniform float diffusion;
uniform float weeko;
uniform sampler2D backdrop;
out vec4 fragColor;

vec3 readPixel(vec2 p) {
  vec2 uv = clamp(p, vec2(0.5), sourceSize - 0.5) / sourceSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  // Transparent margins of a moving pass contain premultiplied colour.
  vec4 sampleColor = texture(backdrop, uv);
  return sampleColor.rgb + (1.0 - sampleColor.a) * mix(.96, .085, dark);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 halfSize = extent * 0.5;
  // Some passes bind a tightly cropped texture instead of the root surface.
  vec2 start = mix(origin, vec2(0.0), lessThanEqual(abs(sourceSize - extent), vec2(2.0)));
  vec2 p = px - start - halfSize;
  float r = min(p.y < 0.0 ? radii.x : radii.y, min(halfSize.x, halfSize.y));
  vec2 q = abs(p) - halfSize + r;
  vec2 corner = max(q, 0.0);
  float len = length(corner);
  vec2 gradient = len > .001 ? corner / len : (q.x > q.y ? vec2(1,0) : vec2(0,1));
  float depth = r - len - min(max(q.x, q.y), 0.0);
  if (weeko > .5 && min(corner.x, corner.y) > .001) {
    // Weeko's Bezier join is (.82r, .82r). A 3.5-norm has the same
    // diagonal intercept. Normalize first so the powers stay bounded.
    vec2 v = corner / len;
    vec2 g = v * v * sqrt(v);
    float field = pow(dot(v, g), 1.0 / 3.5);
    gradient = normalize(g);
    depth = (r / field - len) * dot(gradient, v);
  }
  // A moving clip can include texels outside the analytic lens. Clamping
  // these to depth zero would light the entire exposed strip as a white rim.
  float coverage = smoothstep(-1.0, 0.0, depth);
  depth = max(0.0, depth);
  vec2 normal = sign(p) * gradient;
  float unit = max(pixelRatio, 0.001);
  float span = min(halfSize.x, halfSize.y);
  float shoulder = max(1.0, min(span * .52, 18.0 * unit));
  float u = clamp(depth / shoulder, 0.0, 1.0);
  vec2 toTouch = (contact - .5) * extent - p;
  vec2 focus = toTouch / min(68.0 * unit, span * 2.0);
  float pressure = lift / (1.0 + 2.5 * dot(focus, focus));
  // A rounded shoulder folds the image back towards the centre. The
  // secondary path compresses the perimeter without reading past the clip.
  float bend = 1.0 - sqrt(max(0.0, u * (2.0-u)));
  float reach = min(span * 1.18, 34.0 * unit);
  vec2 ray = px - normal * reach * bend * (1.0 + pressure * .32);
  ray += toTouch * (.09 * pressure);
  vec3 color = readPixel(ray);
  if (diffusion > 0.0) {
    vec2 a = vec2(.92, .38) * diffusion;
    vec2 b = vec2(-a.y, a.x);
    color = (color * 4.0
      + (readPixel(ray+a) + readPixel(ray-a) + readPixel(ray+b) + readPixel(ray-b)) * 2.0
      + readPixel(ray+a+b) + readPixel(ray-a-b)
      + readPixel(ray+a-b) + readPixel(ray-a+b)) * .0625;
  }
  if (u < 1.0) {
    vec2 outer = px + normal * depth * (1.0-u);
    color = mix(color, readPixel(outer), .26 * (1.0-u));
  }
  float y = dot(color, vec3(.2126, .7152, .0722));
  float tone = mix(.55 + .43*y, .065 + .36*y, dark);
  color = vec3(tone) + (color - y) * .61;
  // Protect foreground labels over high-contrast video thumbnails, while
  // preserving the coloured rays at the perimeter.
  float face = smoothstep(.05, .94, u);
  color = mix(color, vec3(mix(.96, .085, dark)), .24 * face);
  vec2 axis = normalize(vec2(-.65, -1.) + lift * (contact-.5) * vec2(2.3,1.35));
  float facing = abs(dot(normal, axis));
  float spec = smoothstep(.28, .98, facing);
  float rim = 1.0 - smoothstep(.55 * unit - .65, .55 * unit + .65, depth);
  float sheen = .075 * spec * bend + .115 * pressure;
  // Slightly soften bright lens-edge reflections in dark appearance only.
  float highlight = (sheen + rim * (.09 + .47 * spec + .16 * pressure)) * mix(1.0, .88, dark);
  color = mix(color, vec3(1.), highlight);
  if (coverage < 1.0) color = mix(readPixel(px), color, coverage);
  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
