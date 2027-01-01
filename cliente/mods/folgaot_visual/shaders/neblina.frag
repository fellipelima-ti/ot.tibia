uniform sampler2D u_Tex0;
uniform sampler2D u_Tex1;
uniform float u_Time;
uniform vec2 u_WalkOffset;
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
  vec3 c = texture2D(u_Tex0, v_TexCoord).rgb;
  vec2 p = (v_TexCoord + u_WalkOffset) * 0.6 + vec2(1.0, 0.3) * u_Time * 0.02;
  vec3 nevoa = texture2D(u_Tex1, p).rgb;
  c = mix(c, vec3(0.62, 0.70, 0.62), nevoa.r * 0.22);
  gl_FragColor = vec4(folgaGrade(c, v_TexCoord, 0.34, vec3(0.97, 1.02, 0.96)), 1.0);
}
