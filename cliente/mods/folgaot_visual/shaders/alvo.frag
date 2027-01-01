uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;
const float passo = 1.0 / 64.0;
void main()
{
  // contorno vermelho pulsando em volta do monstro atacado
  vec4 col = texture2D(u_Tex0, v_TexCoord);
  if (col.a > 0.5) {
    gl_FragColor = col;
    return;
  }
  float a = texture2D(u_Tex0, v_TexCoord + vec2(passo, 0.0)).a + texture2D(u_Tex0, v_TexCoord - vec2(passo, 0.0)).a +
            texture2D(u_Tex0, v_TexCoord + vec2(0.0, passo)).a + texture2D(u_Tex0, v_TexCoord - vec2(0.0, passo)).a;
  if (a > 0.0) {
    float p = 0.65 + 0.35 * (cos(u_Time * 6.0) + 1.0) / 2.0;
    gl_FragColor = vec4(0.95 * p, 0.12 * p, 0.08 * p, p);
  } else {
    gl_FragColor = col;
  }
}
