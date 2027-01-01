#!/usr/bin/env python3
"""FolgaOt - trilha original da abertura do cliente (epica/medieval, re menor, 80 BPM, ~72 s e volta ao inicio).

Composicao propria do FolgaOt, gerada por sintese (sem amostras de audio de terceiros): violoncelo em ostinato,
cordas, trompas, coro e tambores de guerra. Sai em Ogg Vorbis, o formato que o OTClient toca.

Uso: python3 tools/trilha_abertura.py cliente/data/sounds/startup.ogg
O cliente toca data/sounds/startup.ogg na abertura e na tela de login (opcao "Anthem" em Opcoes > Som)
e abaixa o som quando o personagem entra no jogo.
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

TAXA = 44100
BPM = 80
TEMPO = 60.0 / BPM          # uma seminima
COMPASSO = 4 * TEMPO        # 3 s
COMPASSOS = 24
TOTAL = COMPASSOS * COMPASSO
rng = np.random.default_rng(1860)

NOTAS = {'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7,
         'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11}


def hz(nome):
    """'A4' -> 440"""
    nota, oitava = nome[:-1], int(nome[-1])
    midi = 12 * (oitava + 1) + NOTAS[nota]
    return 440.0 * 2 ** ((midi - 69) / 12)


def envelope(n, ataque, soltura, sustentar=1.0):
    env = np.full(n, sustentar)
    a = min(n, int(ataque * TAXA))
    r = min(n - a, int(soltura * TAXA))
    if a > 0:
        env[:a] = np.linspace(0, sustentar, a) ** 1.5
    if r > 0:
        env[n - r:] *= np.linspace(1, 0, r) ** 2
    return env


def aditivo(freq, dur, harm, queda, vibrato=0.0, vib_hz=5.0, vozes=1, desafino=0.0, formante=None):
    """sintese aditiva (sem aliasing): soma de harmonicos com fase integrada, varias vozes levemente desafinadas"""
    n = int(dur * TAXA)
    t = np.arange(n) / TAXA
    saida = np.zeros(n)
    for v in range(vozes):
        cents = (v - (vozes - 1) / 2) * desafino
        f0 = freq * 2 ** (cents / 1200)
        vib = 1 + vibrato * np.sin(2 * np.pi * (vib_hz + 0.3 * v) * t + rng.uniform(0, 6.28)) * np.clip(t / 0.4, 0, 1)
        fase = 2 * np.pi * np.cumsum(f0 * vib) / TAXA
        for k in range(1, harm + 1):
            fk = f0 * k
            if fk > 16000:
                break
            amp = 1.0 / k ** queda
            if formante is not None:
                amp *= formante(fk)
            saida += amp * np.sin(k * fase + rng.uniform(0, 6.28))
    return saida / max(1, vozes)


def cordas(freq, dur):
    s = aditivo(freq, dur + 0.6, 18, 1.1, vibrato=0.004, vozes=5, desafino=9)
    return s * envelope(len(s), 0.45, 0.8)


def violoncelo(freq, dur, forte=1.0):
    s = aditivo(freq, dur + 0.15, 22, 0.95, vibrato=0.006, vib_hz=5.5, vozes=2, desafino=5)
    return forte * s * envelope(len(s), 0.06, 0.25)


def trompa(freq, dur):
    s = aditivo(freq, dur + 0.3, 14, 1.6, vibrato=0.003, vozes=3, desafino=6)
    brilho = np.clip(np.arange(len(s)) / (0.5 * TAXA), 0.35, 1.0)
    return s * envelope(len(s), 0.18, 0.4) * brilho


def _ah(f):
    # formantes de um "ah" cantado
    return (np.exp(-((f - 700) / 160) ** 2) + 0.7 * np.exp(-((f - 1150) / 200) ** 2)
            + 0.25 * np.exp(-((f - 2800) / 300) ** 2) + 0.05)


def coro(freq, dur):
    s = aditivo(freq, dur + 0.8, 30, 0.6, vibrato=0.005, vib_hz=4.6, vozes=6, desafino=12, formante=_ah)
    return s * envelope(len(s), 0.7, 1.0)


def tambor(forte=1.0, grave=1.0):
    """tambor de guerra (taiko): seno com queda de afinacao + batida de ruido"""
    n = int(1.4 * TAXA)
    t = np.arange(n) / TAXA
    f = (48 + 70 * np.exp(-t * 18)) * grave
    corpo = np.sin(2 * np.pi * np.cumsum(f) / TAXA) * np.exp(-t * 3.2)
    ruido = rng.standard_normal(n) * np.exp(-t * 35)
    ruido = sosfilt(butter(2, [80, 900], 'bandpass', fs=TAXA, output='sos'), ruido)
    return forte * (corpo + 0.5 * ruido)


def prato_subindo(dur):
    n = int(dur * TAXA)
    s = sosfilt(butter(2, [4000, 9000], 'bandpass', fs=TAXA, output='sos'), rng.standard_normal(n))
    return s * np.linspace(0, 1, n) ** 3


def vento(dur):
    n = int(dur * TAXA)
    s = sosfilt(butter(2, [200, 1200], 'bandpass', fs=TAXA, output='sos'), rng.standard_normal(n))
    lento = np.interp(np.arange(n), np.linspace(0, n, 12), rng.uniform(0.3, 1.0, 12))
    return s * lento


class Faixa:
    def __init__(self):
        self.l = np.zeros(int((TOTAL + 4) * TAXA))
        self.r = np.zeros_like(self.l)

    def por(self, som, inicio, vol=1.0, pan=0.0):
        i = int(inicio * TAXA)
        som = som[: max(0, len(self.l) - i)]
        self.l[i:i + len(som)] += som * vol * np.sqrt((1 - pan) / 2)
        self.r[i:i + len(som)] += som * vol * np.sqrt((1 + pan) / 2)


def c(n):
    """inicio do compasso n (1 = primeiro)"""
    return (n - 1) * COMPASSO


# harmonia: Dm  Bb  F  C | Dm  Gm  A  A (re menor, com o La maior puxando de volta ao Re)
ACORDES = {
    'Dm': ['D3', 'A3', 'D4', 'F4'], 'Bb': ['Bb2', 'F3', 'Bb3', 'D4'], 'F': ['F2', 'C3', 'A3', 'C4'],
    'C': ['C3', 'G3', 'C4', 'E4'], 'Gm': ['G2', 'D3', 'G3', 'Bb3'], 'A': ['A2', 'E3', 'A3', 'C#4'],
}
PROGRESSAO = ['Dm', 'Bb', 'F', 'C', 'Dm', 'Gm', 'A', 'A']

# ostinato do violoncelo (1 compasso, em colcheias pontuadas/semicolcheias): marcha que nao para
OSTINATO = [(0.0, 0.75, 0), (0.75, 0.25, 0), (1.0, 0.5, 3), (1.5, 0.5, 2), (2.0, 0.75, 0), (2.75, 0.25, -5),
            (3.0, 0.5, -2), (3.5, 0.5, 0)]
RAIZ = {'Dm': 'D3', 'Bb': 'Bb2', 'F': 'F2', 'C': 'C3', 'Gm': 'G2', 'A': 'A2'}

# tema principal (compassos 9-16), em tempos: (nota, duracao)
TEMA = [
    [('A4', 2), ('D5', 1), ('E5', 1)],
    [('F5', 1.5), ('E5', 0.5), ('D5', 2)],
    [('C5', 1), ('F5', 1), ('A5', 1), ('G5', 1)],
    [('E5', 3), ('C5', 1)],
    [('D5', 2), ('F5', 1), ('A5', 1)],
    [('Bb5', 1.5), ('A5', 0.5), ('G5', 2)],
    [('A5', 1), ('G5', 0.5), ('F5', 0.5), ('E5', 1), ('C#5', 1)],
    [('E5', 4)],
]


def semitons(nome, st):
    return hz(nome) * 2 ** (st / 12)


def compor():
    f = Faixa()
    f.por(vento(TOTAL + 2), 0, 0.035)

    # 1-4: abertura sombria - bordao de Re e La, tambor distante
    for n in range(1, 5):
        f.por(cordas(hz('D2'), COMPASSO), c(n), 0.10)
        f.por(cordas(hz('A2'), COMPASSO), c(n), 0.07, -0.3)
        f.por(tambor(0.55, 0.9), c(n), 0.35)
    f.por(trompa(hz('D3'), 2 * COMPASSO), c(3), 0.10, 0.2)

    # 5-24: ostinato do violoncelo seguindo a harmonia
    for n in range(5, 23):
        acorde = PROGRESSAO[(n - 5) % 8] if n >= 9 else 'Dm'
        raiz = RAIZ[acorde]
        base = hz(raiz) * (2 if hz(raiz) < 110 else 1)
        for ini, dur, st in OSTINATO:
            forte = 1.0 if ini in (0.0, 2.0) else 0.75
            f.por(violoncelo(base * 2 ** (st / 12), dur * TEMPO, forte), c(n) + ini * TEMPO, 0.13, -0.25)

    # 5-8: cordas entram; tambores no 1 e no 3
    for n in range(5, 9):
        for nota in ACORDES['Dm']:
            f.por(cordas(hz(nota), COMPASSO), c(n), 0.045, rng.uniform(-0.5, 0.5))
        f.por(tambor(0.8), c(n), 0.45)
        f.por(tambor(0.6, 1.2), c(n) + 2 * TEMPO, 0.40)
    f.por(prato_subindo(COMPASSO), c(8), 0.012)

    # 9-16 e 17-20: tema (trompas) sobre a harmonia; 17-20 volta o tema uma oitava acima com coro
    def harmonia(n, acorde, vol):
        for nota in ACORDES[acorde]:
            f.por(cordas(hz(nota), COMPASSO), c(n), vol, rng.uniform(-0.6, 0.6))
        f.por(cordas(hz(RAIZ[acorde]) / 2 if hz(RAIZ[acorde]) > 90 else hz(RAIZ[acorde]), COMPASSO), c(n), vol * 1.6)

    def tambores(n, cheio):
        f.por(tambor(1.0), c(n), 0.55)
        f.por(tambor(0.7, 1.25), c(n) + 1.5 * TEMPO, 0.40, 0.3)
        f.por(tambor(0.9), c(n) + 2 * TEMPO, 0.50)
        if cheio:
            for k, t in enumerate((3.0, 3.25, 3.5, 3.75)):
                f.por(tambor(0.45 + 0.1 * k, 1.5), c(n) + t * TEMPO, 0.35, -0.3)

    for i, n in enumerate(range(9, 17)):
        acorde = PROGRESSAO[i]
        harmonia(n, acorde, 0.05)
        tambores(n, n in (12, 16))
        t = 0.0
        for nota, dur in TEMA[i]:
            f.por(trompa(hz(nota), dur * TEMPO), c(n) + t * TEMPO, 0.16, 0.15)
            f.por(trompa(hz(nota) / 2, dur * TEMPO), c(n) + t * TEMPO, 0.08, -0.15)
            t += dur
    f.por(prato_subindo(COMPASSO), c(16), 0.016)

    # 17-20: apice - coro + cordas agudas com o tema, tambores cheios
    for i, n in enumerate(range(17, 21)):
        acorde = ['Dm', 'Bb', 'Gm', 'A'][i]
        harmonia(n, acorde, 0.06)
        for nota in ACORDES[acorde][1:]:
            f.por(coro(hz(nota) * 2, COMPASSO), c(n), 0.035, rng.uniform(-0.5, 0.5))
        tambores(n, True)
        frase = [TEMA[0], TEMA[1], TEMA[5], TEMA[6]][i]
        t = 0.0
        for nota, dur in frase:
            f.por(cordas(hz(nota), dur * TEMPO), c(n) + t * TEMPO, 0.09, 0.3)
            f.por(trompa(hz(nota) / 2, dur * TEMPO), c(n) + t * TEMPO, 0.13, -0.1)
            t += dur

    # 21-24: volta ao silencio - Re final, tambores espacados, e o bordao para emendar no comeco
    harmonia(21, 'Dm', 0.055)
    f.por(trompa(hz('D4'), 2 * COMPASSO), c(21), 0.14)
    f.por(trompa(hz('A3'), 2 * COMPASSO), c(21), 0.10, -0.2)
    f.por(coro(hz('D4'), 2 * COMPASSO), c(21), 0.03)
    f.por(tambor(1.0, 0.85), c(21), 0.6)
    f.por(tambor(0.7, 0.85), c(22), 0.45)
    for n in (23, 24):
        f.por(cordas(hz('D2'), COMPASSO), c(n), 0.09)
        f.por(cordas(hz('A2'), COMPASSO), c(n), 0.06, -0.3)
    f.por(tambor(0.5, 0.9), c(23), 0.3)
    f.por(tambor(0.4, 0.9), c(24), 0.25)
    return f


def reverberar(x, seg=2.6, mistura=0.28):
    n = int(seg * TAXA)
    t = np.arange(n) / TAXA
    ir = rng.standard_normal(n) * np.exp(-t * 6.9 / seg)
    ir = sosfilt(butter(1, 5000, 'lowpass', fs=TAXA, output='sos'), ir)
    ir /= np.sqrt(np.sum(ir ** 2))
    molhado = fftconvolve(x, ir)[: len(x)]
    return (1 - mistura) * x + mistura * molhado * 0.6


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else 'startup.ogg'
    f = compor()
    l, r = reverberar(f.l), reverberar(f.r)
    # o que passa do fim volta para o comeco (a musica repete sem corte)
    fim = int(TOTAL * TAXA)
    for canal in (l, r):
        sobra = canal[fim:].copy()
        canal[: len(sobra)] += sobra
    l, r = l[:fim], r[:fim]
    pico = max(np.abs(l).max(), np.abs(r).max())
    l, r = l / pico * 0.89, r / pico * 0.89
    estereo = (np.stack([l, r], axis=1) * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'trilha.wav')
        import wave
        with wave.open(wav, 'wb') as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(TAXA)
            w.writeframes(estereo.tobytes())
        os.makedirs(os.path.dirname(os.path.abspath(saida)), exist_ok=True)
        formato = ['-c:a', 'libvorbis', '-q:a', '4'] if saida.endswith('.ogg') else []
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav] + formato + [saida], check=True)
    print(f'{saida}: {TOTAL:.0f} s, {os.path.getsize(saida) // 1024} KB')


if __name__ == '__main__':
    main()
