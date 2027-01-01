uniform sampler2D u_Tex0;
uniform float u_Time;
varying vec2 v_TexCoord;

vec3 folgaGrade(vec3 c, vec2 uv, float vinheta, vec3 tom)
{
  float l = dot(c, vec3(0.299, 0.587, 0.114));
  c = mix(vec3(l), c, 1.12);                 // um pouco mais de cor
  c = (c - 0.5) * 1.06 + 0.5;                // um pouco mais de contraste
  c *= tom;
  vec2 d = uv - vec2(0.5);
  float v = smoothstep(0.85, 0.25, length(d * vec2(1.0, 1.15)));
  c *= mix(1.0 - vinheta, 1.0, v);           // bordas mais escuras: profundidade
  return clamp(c, 0.0, 1.0);
}
void main(void)
{
  // ar tremendo de calor, fraco e mais forte no alto da tela
  vec2 uv = v_TexCoord;
  float forca = 0.0016 * (1.2 - uv.y);
  uv.x += sin(uv.y * 90.0 + u_Time * 3.2) * forca;
  uv.y += cos(uv.x * 70.0 + u_Time * 2.4) * forca * 0.6;
  vec3 c = texture2D(u_Tex0, uv).rgb;
  gl_FragColor = vec4(folgaGrade(c, v_TexCoord, 0.30, vec3(1.08, 1.01, 0.88)), 1.0);
}
