in vec3 pos;
in vec4 color;
in vec2 tex_coords;
uniform mat4 transform;
uniform vec4 rect;     // x, y, w, h auf dem Raster 800 x 600
uniform float depth;
uniform vec2 px;       // Pixel je Rastereinheit
uniform vec2 tilt;     // Drehung um die senkrechte und die waagerechte Achse
uniform float grow;    // Rand fuer Schatten und Leuchten in Pixeln
out vec2 p;            // Lage zur Mitte in Pixeln
void main()
{
  vec2 h = rect.zw * 0.5 * px + grow;
  vec2 l = (tex_coords * 2.0 - 1.0) * h;
  p = l;
  vec3 q = vec3(l.x * cos(tilt.x), l.y * cos(tilt.y), l.x * sin(tilt.x) + l.y * sin(tilt.y));
  float w = max(0.2, 1.0 + q.z / 1100.0);
  vec2 c = rect.xy + rect.zw * 0.5;
  vec4 o = transform * vec4(c + q.xy / w / px, depth, 1.0);
  gl_Position = vec4(o.xyz * w, w) + 0.0 * color + 0.0 * vec4(pos, 0.0);
}
