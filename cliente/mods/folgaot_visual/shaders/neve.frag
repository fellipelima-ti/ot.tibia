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
  vec2 p1 = (v_TexCoord + u_WalkOffset + vec2(0.35, 1.0) * u_Time * 0.05) / 0.12;
  vec2 p2 = (v_TexCoord + u_WalkOffset + vec2(-0.2, 1.0) * u_Time * 0.035) / 0.2;
  vec3 neve = texture2D(u_Tex1, p1).rgb * 0.28 + texture2D(u_Tex1, p2).rgb * 0.16;
  gl_FragColor = vec4(folgaGrade(c + neve, v_TexCoord, 0.30, vec3(0.93, 0.98, 1.08)), 1.0);
}
