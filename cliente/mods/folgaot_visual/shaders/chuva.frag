uniform sampler2D u_Tex0;
uniform float u_Time;
uniform vec2 u_Resolution;
uniform vec2 u_WalkOffset;
varying vec2 v_TexCoord;

// efeito maquete: o alto e o pe da tela levemente desfocados, o centro (em volta do personagem) nitido
vec3 folgaLer(vec2 uv)
{
  vec3 c = texture2D(u_Tex0, uv).rgb;
  float borda = smoothstep(0.26, 0.5, abs(uv.y - 0.5));
  if (borda <= 0.0 || u_Resolution.x < 100.0)
    return c;
  vec2 px = (borda * 2.2) / max(u_Resolution, vec2(1.0));
  vec3 s = c * 2.0;
  s += texture2D(u_Tex0, uv + vec2( px.x, 0.0)).rgb;
  s += texture2D(u_Tex0, uv + vec2(-px.x, 0.0)).rgb;
  s += texture2D(u_Tex0, uv + vec2(0.0,  px.y)).rgb;
  s += texture2D(u_Tex0, uv + vec2(0.0, -px.y)).rgb;
  s += texture2D(u_Tex0, uv + px * 0.7).rgb;
  s += texture2D(u_Tex0, uv - px * 0.7).rgb;
  s += texture2D(u_Tex0, uv + vec2(px.x, -px.y) * 0.7).rgb;
  s += texture2D(u_Tex0, uv + vec2(-px.x, px.y) * 0.7).rgb;
  return s / 10.0;
}

float folgaRuido(vec2 p)
{
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
  float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
  float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
  float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// sombra de nuvens passando devagar pelo chao (multiplica a cor: 1 = sem sombra)
float folgaNuvens(vec2 uv, float forca)
{
  vec2 p = (uv + u_WalkOffset) * vec2(2.6, 1.6) + vec2(u_Time * 0.018, u_Time * 0.007);
  float n = folgaRuido(p) * 0.6 + folgaRuido(p * 2.1 + 3.7) * 0.3 + folgaRuido(p * 4.3 + 9.1) * 0.1;
  return 1.0 - forca * smoothstep(0.42, 0.72, n);
}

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

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float gotas(vec2 uv, float escala, float vel)
{
  uv.x += uv.y * 0.18;                               // chuva inclinada
  uv *= vec2(escala, escala * 0.35);
  uv.y += u_Time * vel;
  vec2 cel = floor(uv);
  vec2 f = fract(uv);
  float h = hash(cel);
  if (h < 0.72) return 0.0;
  float x = abs(f.x - 0.2 - 0.6 * hash(cel + 7.0));
  return smoothstep(0.035, 0.0, x) * smoothstep(0.0, 0.5, f.y) * smoothstep(1.0, 0.6, f.y);
}
void main(void)
{
  vec2 uv = v_TexCoord + u_WalkOffset;
  vec3 c = folgaLer(v_TexCoord) * 0.86;              // tempo nublado
  float g = gotas(uv, 38.0, 9.0) * 0.35 + gotas(uv + 0.37, 60.0, 13.0) * 0.22;
  c += vec3(0.75, 0.8, 0.9) * g;
  gl_FragColor = vec4(folgaGrade(c, v_TexCoord, 0.36, vec3(0.95, 0.98, 1.04)), 1.0);
}
