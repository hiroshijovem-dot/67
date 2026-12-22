#!/usr/bin/env python3
"""Sintetiza todos os sons e musicas do jogo (originais) com numpy.
Uso: python3 ferramentas/gerar_audio.py   (precisa de numpy e ffmpeg)"""
import os, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np

AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
SR = 22050
MR = 32000


def grava(nome, x, sr=SR, pico=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.abs(x).max() + 1e-9) * pico
    if x.ndim == 1:
        x = x[:, None]
    with wave.open(os.path.join(AQUI, nome + ".wav"), "wb") as w:
        w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def tt(d, sr=SR): return np.arange(int(d * sr)) / sr
def ruido(n, s=0): return np.random.default_rng(s).uniform(-1, 1, n)
def env(n, a, d, sr=SR):
    t = np.arange(n) / sr
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / d)


def filtro(x, lo=0, hi=1e9, sr=SR, ordem=2):
    """Passa-faixa suave no dominio da frequencia."""
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / sr) + 1e-6
    g = 1 / np.sqrt(1 + (f / hi) ** (2 * ordem))
    if lo > 0: g *= 1 / np.sqrt(1 + (lo / f) ** (2 * ordem))
    return np.fft.irfft(X * g, len(x))


def fase(f, sr=SR): return 2 * np.pi * np.cumsum(f) / sr
def laco(x, sobra):
    """Emenda o fim com o comeco para repetir sem clique."""
    n = len(x) - sobra; k = np.linspace(0, 1, sobra)
    y = x[:n].copy(); y[:sobra] = x[:sobra] * np.sqrt(k) + x[n:] * np.sqrt(1 - k)
    return y


# ------------------------------------------------------------------ efeitos

def motores():
    for nome, f0, cil, s in [("motor", 46, 2, 1), ("motor_moto", 74, 1, 2), ("motor_grave", 32, 3, 3)]:
        d = 24 / f0 * 2; t = tt(d); x = np.zeros_like(t)
        for h in range(1, 22):
            a = 1 / h ** 0.95 * (1.5 if h % (cil + 1) == 0 else 0.75)
            x += a * np.sin(2 * np.pi * f0 * h / 2 * t + h * h * 0.7)
        x *= 1 + 0.35 * np.sin(2 * np.pi * f0 / 2 * t)
        r = filtro(ruido(len(t), s), 150, 1300) * (0.5 + 0.5 * np.sin(2 * np.pi * f0 * t)) * 2.2
        grava(nome, np.tanh((x + r) * 0.75), pico=0.6)


def sfx():
    t = tt(1.6); f = 760 + 40 * np.sin(2 * np.pi * 7 * t)
    x = filtro(ruido(len(t), 4), 500, 2400) * 0.9 + 0.5 * np.sin(fase(f)) + 0.3 * np.sin(fase(f * 1.51))
    grava("pneu", laco(x, 6000), pico=0.45)
    t = tt(2.4); f = 690 + 300 * (0.5 - 0.5 * np.cos(2 * np.pi * t / 1.2))
    grava("sirene", filtro(np.tanh(2 * np.sin(fase(f))) + 0.3 * np.sin(fase(f * 2)), 300, 3500), pico=0.4)
    r = ruido(SR * 9, 6); n = len(r); t = np.arange(n) / SR
    o = filtro(r, 60, 900) * (0.35 + 0.65 * (0.5 - 0.5 * np.cos(2 * np.pi * t / 4.0)) ** 2) + filtro(r, 900, 5000) * 0.35 * (0.5 - 0.5 * np.cos(2 * np.pi * t / 4.0 - 0.8)) ** 4
    grava("mar", laco(o, SR), pico=0.5)
    c = filtro(ruido(SR * 9, 7), 40, 260) + 0.1 * filtro(ruido(SR * 9, 8), 400, 1500)
    for k, (q, fr) in enumerate([(1.2, 2600), (3.7, 3100), (4.0, 2900), (6.5, 2500)]):
        i = int(q * SR); m = tt(0.35); f = fr + 500 * np.sin(2 * np.pi * 9 * m)
        c[i:i + len(m)] += 0.12 * np.sin(fase(f)) * np.sin(np.pi * m / 0.35) ** 2 * (np.sin(2 * np.pi * 13 * m) > 0)
    grava("cidade", laco(c, SR), pico=0.4)
    r = ruido(SR * 5, 9)
    g = filtro(r, 700, 7000) * 0.6 + filtro(r, 60, 300) * 0.4
    grava("chuva", laco(g, SR), pico=0.4)
    t = tt(0.6); e = np.minimum(1, t / 0.01) * np.minimum(1, (0.6 - t) / 0.05)
    grava("buzina", e * np.tanh(1.8 * (np.sin(2 * np.pi * 392 * t) + np.sin(2 * np.pi * 494 * t))), pico=0.5)
    grava("buzina_moto", e * np.tanh(2 * np.sin(2 * np.pi * 740 * t) + np.sin(2 * np.pi * 745 * t)), pico=0.4)
    for nome, d, gr, s in [("batida", 0.35, 0.09, 10), ("batida_forte", 0.9, 0.2, 11)]:
        n = int(d * SR); r = ruido(n, s); t = np.arange(n) / SR
        x = filtro(r, 60, 700) * env(n, 0.002, gr) * 1.6 + filtro(r, 1500, 7000) * env(n, 0.001, gr * 0.5) * 0.7
        for f in (411, 673, 1127, 1720): x += 0.16 * np.sin(2 * np.pi * f * t + f) * env(n, 0.001, gr * 0.8)
        if nome == "batida_forte":
            for k in range(14):
                i = int((0.12 + 0.045 * k) * SR); m = n - i
                x[i:] += 0.09 * np.sin(2 * np.pi * (2600 + 377 * (k * 7 % 11)) * np.arange(m) / SR) * env(m, 0.001, 0.05)
        grava(nome, np.tanh(x * 1.3))
    n = int(2.4 * SR); r = ruido(n, 12); t = np.arange(n) / SR
    x = filtro(r, 25, 260) * env(n, 0.004, 0.6) * 3 + filtro(r, 300, 3500) * env(n, 0.002, 0.16) * 1.2 + np.sin(fase(90 * np.exp(-t * 3) + 28)) * env(n, 0.003, 0.4) * 1.3
    grava("explosao", np.tanh(x * 1.5), pico=0.95)
    for nome, g, a, s in [("tiro", 0.055, 1.0, 13), ("tiro_leve", 0.032, 0.7, 14)]:
        n = int(0.5 * SR); r = ruido(n, s); t = np.arange(n) / SR
        x = filtro(r, 250, 6000) * env(n, 0.0006, g) * 1.6 + np.sin(fase(170 * np.exp(-t * 22) + 48)) * env(n, 0.001, g * 1.2) + filtro(r, 200, 1400) * env(n, 0.02, 0.14) * 0.22
        grava(nome, np.tanh(x * 1.6 * a))
    n = int(0.6 * SR); t = np.arange(n) / SR
    grava("lanca", np.tanh(np.sin(fase(420 * np.exp(-t * 9) + 60)) * env(n, 0.004, 0.13) * 1.6 + filtro(ruido(n, 15), 200, 1800) * env(n, 0.004, 0.09)))
    grava("vazio", filtro(ruido(900, 16), 1800, 6000) * env(900, 0.001, 0.008), pico=0.4)
    n = int(0.4 * SR); x = np.zeros(n)
    for q, f in ((0.0, 1700), (0.14, 1300), (0.2, 2300)):
        i = int(q * SR); m = n - i; x[i:] += filtro(ruido(m, int(f)), f * 0.5, f * 2) * env(m, 0.001, 0.018)
    grava("recarga", x, pico=0.5)
    n = int(0.25 * SR); t = np.arange(n) / SR; r = ruido(n, 17)
    grava("soco", np.tanh(1.6 * (np.sin(fase(150 * np.exp(-t * 20) + 45)) * env(n, 0.002, 0.05) + filtro(r, 400, 2500) * env(n, 0.001, 0.018))))
    grava("vento", filtro(r, 500, 1800) * np.sin(np.pi * np.arange(n) / n) ** 2, pico=0.35)
    n = int(0.45 * SR); t = np.arange(n) / SR
    grava("tombo", np.tanh(1.5 * (np.sin(fase(85 * np.exp(-t * 8) + 38)) * env(n, 0.003, 0.09) + filtro(ruido(n, 18), 100, 900) * env(n, 0.003, 0.06))))
    n = int(0.11 * SR)
    grava("passo", filtro(ruido(n, 19), 150, 1600) * env(n, 0.003, 0.018), pico=0.5)
    n = int(0.2 * SR)
    grava("pulo", filtro(ruido(n, 20), 300, 1400) * np.sin(np.pi * np.arange(n) / n), pico=0.35)
    n = int(0.42 * SR); t = np.arange(n) / SR; x = np.zeros(n)
    for q, g in ((0, 0.4), (0.16, 1.0)):
        i = int(q * SR); m = n - i; x[i:] += g * (filtro(ruido(m, 21), 80, 900) * env(m, 0.002, 0.04) + 0.5 * np.sin(2 * np.pi * 95 * np.arange(m) / SR) * env(m, 0.002, 0.05))
    grava("porta", x, pico=0.6)
    n = int(1.1 * SR); r = ruido(n, 22)
    grava("agua", filtro(r, 300, 3800) * env(n, 0.03, 0.25) + filtro(r, 80, 500) * env(n, 0.01, 0.12), pico=0.7)
    n = int(0.5 * SR); t = np.arange(n) / SR; x = filtro(ruido(n, 23), 500, 5000) * env(n, 0.001, 0.03)
    for f in (523, 871, 1340, 2210): x += 0.35 * np.sin(2 * np.pi * f * t + f) * env(n, 0.001, 0.09)
    grava("lata", x, pico=0.6)
    grava("madeira", filtro(ruido(n, 24), 150, 1500) * env(n, 0.002, 0.045) + 0.5 * np.sin(2 * np.pi * 215 * t) * env(n, 0.002, 0.05), pico=0.6)
    # vozes: vogais com formantes
    def voz(d, f0, f1, fms, s):
        n = int(d * SR); t = np.arange(n) / SR; f = np.linspace(f0, f1, n) * (1 + 0.02 * np.sin(2 * np.pi * 6 * t))
        g = np.sign(np.sin(fase(f))) * 0.4 + 0.6 * (2 * ((fase(f) / (2 * np.pi)) % 1) - 1)
        x = sum(a * filtro(g, fm * 0.86, fm * 1.14) for fm, a in fms)
        return x * np.sin(np.pi * np.minimum(1, np.arange(n) / n)) ** 0.6
    grava("ai", voz(0.28, 330, 215, [(820, 1), (1350, 0.6), (2800, 0.2)], 1), pico=0.6)
    grava("grito", voz(0.6, 420, 560, [(850, 1), (1500, 0.7), (2900, 0.4)], 2), pico=0.6)
    for i, (fm, f0) in enumerate([([(750, 1), (1250, 0.6)], 170), ([(420, 1), (2000, 0.5)], 180), ([(480, 1), (900, 0.7)], 165), ([(330, 1), (2300, 0.4)], 190)]):
        grava("voz%d" % i, voz(0.12, f0, f0 * 0.93, fm, i), pico=0.5)
    def sino(notas, passo, d, dec):
        n = int(d * SR); x = np.zeros(n)
        for k, m in enumerate(notas):
            i = int(k * passo * SR); q = n - i; t = np.arange(q) / SR; f = 440 * 2 ** ((m - 69) / 12)
            x[i:] += (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * 2 * f * t) + 0.15 * np.sin(2 * np.pi * 3.01 * f * t)) * env(q, 0.002, dec)
        return x
    grava("moeda", sino([88, 93], 0.06, 0.45, 0.1), pico=0.5)
    grava("item", sino([74, 81], 0.07, 0.5, 0.12), pico=0.5)
    grava("caju", sino([76, 79, 83, 88, 91], 0.075, 1.1, 0.22), pico=0.55)
    grava("clique", sino([84], 0, 0.08, 0.018), pico=0.4)
    grava("alerta", sino([66, 72, 66, 72], 0.1, 0.7, 0.09), pico=0.5)
    grava("ponto", sino([79, 86], 0.08, 0.6, 0.14), pico=0.5)
    # vinhetas de missao
    for nome, seq, ac in [("missao_ok", [62, 66, 69, 74, 78, 81], [50, 57, 62, 66, 69]), ("missao_ruim", [65, 63, 60, 56], [44, 51, 56, 59])]:
        n = int(3.2 * SR); x = np.zeros(n)
        for k, m in enumerate(seq):
            i = int(k * 0.13 * SR); q = n - i; t = np.arange(q) / SR; f = 440 * 2 ** ((m - 69) / 12)
            x[i:] += 0.6 * filtro(np.sign(np.sin(2 * np.pi * f * t)) + np.sin(2 * np.pi * f * t), 100, 2600) * env(q, 0.005, 0.3)
        i = int(len(seq) * 0.13 * SR)
        for m in ac:
            q = n - i; t = np.arange(q) / SR; f = 440 * 2 ** ((m - 69) / 12)
            x[i:] += 0.35 * (2 * ((f * t) % 1) - 1) * env(q, 0.01, 0.7)
        grava(nome, filtro(x, 60, 4000), pico=0.6)


# ------------------------------------------------------------------ musica

class Faixa:
    def __init__(s, bpm, compassos):
        s.b = 60 / bpm; s.n = int(compassos * 4 * s.b * MR); s.x = np.zeros((s.n + MR * 3, 2))

    def poe(s, beat, som, g=1.0, pan=0.0):
        i = int(beat * s.b * MR); m = min(len(som), len(s.x) - i)
        if m <= 0: return
        s.x[i:i + m, 0] += som[:m] * g * np.sqrt(0.5 * (1 - pan)); s.x[i:i + m, 1] += som[:m] * g * np.sqrt(0.5 * (1 + pan))

    def fecha(s, nome, eco=0.0, eco_t=0.75, brilho=9000):
        x = s.x
        if eco:
            d = int(eco_t * s.b * MR); y = x.copy()
            for k in range(1, 4):
                z = np.zeros_like(x); z[d * k:] = x[:-d * k]; y += z[:, ::(-1 if k % 2 else 1)] * eco ** k
            x = y
        cauda = x[s.n:].copy(); x = x[:s.n].copy(); x[:len(cauda)] += cauda  # a cauda volta no comeco: laco perfeito
        x = np.stack([filtro(x[:, c], 28, brilho, MR) for c in (0, 1)], 1)
        x = np.tanh(x / (np.abs(x).max() * 0.55))
        grava("_" + nome, x, MR, 0.8)
        w = os.path.join(AQUI, "_" + nome + ".wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "3", os.path.join(AQUI, nome + ".ogg")], check=True)
        os.remove(w)


def hz(m): return 440 * 2 ** ((m - 69) / 12)
def bumbo(f=48, d=0.16, v=1.0):
    n = int(0.45 * MR); t = np.arange(n) / MR
    return v * np.sin(fase(f + 130 * np.exp(-t * 32), MR)) * env(n, 0.001, d, MR)
def caixa(s=1, d=0.09):
    n = int(0.3 * MR); t = np.arange(n) / MR
    return filtro(ruido(n, s), 900, 8000, MR) * env(n, 0.001, d, MR) * 0.9 + np.sin(2 * np.pi * 190 * t) * env(n, 0.001, 0.05, MR) * 0.5
def chimbal(d=0.03, s=2):
    n = int(0.25 * MR); return filtro(ruido(n, s), 6500, 15000, MR) * env(n, 0.001, d, MR)
def ganza(s=3):
    n = int(0.12 * MR); return filtro(ruido(n, s), 4000, 11000, MR) * np.sin(np.pi * np.arange(n) / n) ** 2
def tambor(f, d=0.12):
    n = int(0.5 * MR); t = np.arange(n) / MR
    return np.sin(fase(f * (1 + 0.5 * np.exp(-t * 40)), MR)) * env(n, 0.001, d, MR) + filtro(ruido(n, int(f)), 800, 4000, MR) * env(n, 0.001, 0.01, MR) * 0.4
def aro():
    n = int(0.1 * MR); t = np.arange(n) / MR
    return (np.sin(2 * np.pi * 1650 * t) + np.sin(2 * np.pi * 820 * t)) * env(n, 0.0005, 0.014, MR)
def corda(m, d, brilho=0.5, s=0):
    """Violao de nylon: Karplus-Strong."""
    N = int(round(MR / hz(m))); n = int(d * MR); buf = filtro(ruido(N, s + m), 0, 900 + 5000 * brilho, MR); buf /= np.abs(buf).max() + 1e-9
    linhas = [buf]; dec = 0.996 - 0.004 * brilho
    for _ in range(n // N + 1):
        buf = dec * (0.5 * buf + 0.25 * np.roll(buf, 1) + 0.25 * np.roll(buf, -1)) if brilho < 0.9 else dec * 0.5 * (buf + np.roll(buf, 1)); linhas.append(buf)
    x = np.concatenate(linhas)[:n]; f = int(0.03 * MR); x[-f:] *= np.linspace(1, 0, f); return x
def baixo(m, d, tipo="redondo"):
    n = int(d * MR); t = np.arange(n) / MR; f = hz(m)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.1 * np.sin(6 * np.pi * f * t) if tipo == "redondo" else filtro(2 * ((f * t) % 1) - 1, 0, 700, MR) * 1.3
    return x * np.minimum(1, t / 0.006) * np.minimum(1, (d - t) / 0.03) * np.exp(-t / (d * 1.6))
def sopro(m, d, vib=5.2):
    n = int(d * MR); t = np.arange(n) / MR; f = hz(m) * (1 + 0.006 * np.sin(2 * np.pi * vib * t) * np.minimum(1, t / 0.3))
    p = fase(f, MR); e = np.minimum(1, t / 0.05) * np.minimum(1, (d - t) / 0.08)
    return (np.sin(p) + 0.25 * np.sin(2 * p) + 0.08 * np.sin(3 * p) + 0.05 * filtro(ruido(n, m), 1500, 6000, MR)) * e
def serra(m, d, corte=2500, a=0.01, des=0.004):
    n = int(d * MR); t = np.arange(n) / MR; x = sum(2 * ((hz(m) * (1 + k * des) * t + 0.3 * k) % 1) - 1 for k in (-1, 0, 1))
    return filtro(x, 80, corte, MR) * np.minimum(1, t / a) * np.minimum(1, (d - t) / 0.05) / 3
def tecla(m, d):
    n = int(d * MR); t = np.arange(n) / MR; f = hz(m)
    return np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t * 6) * np.sin(2 * np.pi * f * 2 * t)) * np.exp(-t / (0.35 * d + 0.12)) * np.minimum(1, t / 0.004) * np.minimum(1, (d - t) / 0.03)


def onda_mansa():
    """Radio Onda Mansa: violao, baixo, ganza e um assobio de flauta."""
    f = Faixa(84, 16); r = np.random.default_rng(3)
    ac = [([50, 57, 60, 65, 69], 38), ([55, 59, 65, 69, 74], 43), ([48, 55, 59, 64, 67], 36), ([53, 57, 60, 64, 69], 41),
          ([52, 58, 62, 67, 70], 40), ([57, 61, 67, 70, 73], 45), ([50, 57, 60, 65, 72], 38), ([55, 59, 63, 65, 73], 43)]
    lev = [0, 0.75, 1.5, 2.5, 3.25]
    for c in range(16):
        a, b = ac[c % 8]
        for k, q in enumerate(lev):
            for j, m in enumerate(a[1:]): f.poe(c * 4 + q + j * 0.012, corda(m + 0, 1.1, 0.35, j), 0.26 * (1 if k in (0, 3) else 0.75), -0.25)
        f.poe(c * 4, baixo(b, 0.9), 0.5); f.poe(c * 4 + 1.5, baixo(b + 7, 0.4), 0.36); f.poe(c * 4 + 2, baixo(b + 7, 0.8), 0.45); f.poe(c * 4 + 3.5, baixo(b, 0.35), 0.32)
        for k in range(16): f.poe(c * 4 + k * 0.25, ganza(k), 0.1 if k % 4 == 2 else 0.05, 0.4)
        for q in (0, 0.75, 1.5, 2.5, 3.0) if c % 2 == 0 else (0.5, 1.25, 2.0, 3.0): f.poe(c * 4 + q, aro(), 0.12, 0.2)
        f.poe(c * 4, bumbo(50, 0.1), 0.25); f.poe(c * 4 + 2, bumbo(50, 0.1), 0.3)
    mel = [(0.5, 77, 1), (1.5, 76, .5), (2, 74, 1.5), (4, 74, .75), (4.75, 71, .75), (5.5, 69, 2), (8.5, 67, .5), (9, 71, .5), (9.5, 74, 1), (10.5, 76, 1.5), (12, 72, 1), (13, 69, 2),
           (16.5, 70, 1), (17.5, 74, .5), (18, 79, 1.5), (20, 77, .75), (20.75, 76, .75), (21.5, 73, 2), (24.5, 72, .5), (25, 77, 1.5), (26.5, 76, .5), (27, 74, 1), (28, 71, 1), (29, 74, 2.5)]
    for q, m, d in mel:
        f.poe(q, sopro(m, d * f.b * 0.95), 0.2, 0.15); f.poe(q + 32, corda(m, d * f.b + 0.5, 0.7), 0.34, 0.15)
    f.fecha("radio_onda", 0.22, 0.75, 8000)


def dende_fm():
    """Dende FM: batida de baile com tamborzao proprio, baixo e sintetizador."""
    f = Faixa(130, 24); r = np.random.default_rng(5)
    base = [45, 45, 48, 43]
    for c in range(24):
        cheio = 4 <= c < 20 and not (c % 8 == 7); b = base[(c // 2) % 4]
        for q in (0, 1.5, 2.5) if cheio else (0, 2.5): f.poe(c * 4 + q, bumbo(46, 0.2), 0.85)
        for q in (0.75, 1.5, 2.25, 3, 3.5): f.poe(c * 4 + q, caixa(4, 0.05), 0.3 if q in (1.5, 3) else 0.17, 0.1)
        for k, q in enumerate((0.5, 1.0, 1.75, 2.0, 2.75, 3.25)): f.poe(c * 4 + q, tambor([196, 147, 220, 165, 196, 247][k]), 0.34 if cheio else 0.2, -0.3 + 0.12 * k)
        if cheio:
            for k in range(8): f.poe(c * 4 + k * 0.5 + 0.25, chimbal(), 0.14, 0.3)
            for q, dd in ((0, .7), (1.5, .4), (2.5, .5), (3.25, .4)): f.poe(c * 4 + q, baixo(b - 12 + (7 if q == 3.25 else 0), dd * f.b * 1.6, "serra"), 0.42)
        if c >= 8 or c < 4:
            riff = [(0, 69), (0.5, 72), (0.75, 69), (1.5, 76), (2, 74), (2.75, 72), (3.25, 67)] if c % 2 == 0 else [(0, 69), (0.75, 67), (1.5, 64), (2.25, 67), (3, 69), (3.5, 70)]
            for q, m in riff: f.poe(c * 4 + q, tecla(m + (12 if c >= 16 else 0) + (b - 45 if b != 43 else -2), 0.35), 0.22, 0.25)
        if c % 8 == 7:
            for k in range(8): f.poe(c * 4 + 2 + k * 0.25, tambor(140 + 22 * k), 0.4, -0.4 + k * 0.1)
        if 12 <= c < 20:
            for q in (0, 1.5, 3):
                for m in (57, 60, 64): f.poe(c * 4 + q, serra(m + (b - 45), 0.22, 2600), 0.15, -0.35)
    f.fecha("radio_dende", 0.16, 0.75, 11000)


def sucata_fm():
    """Sucata FM: rock de garagem com sintetizador."""
    f = Faixa(116, 24)
    pr = [40, 40, 43, 38, 40, 40, 47, 45]
    def guita(m, d, g=1.0):
        n = int(d * MR); t = np.arange(n) / MR; x = sum(2 * ((hz(q) * (1 + e) * t) % 1) - 1 for q in (m, m + 7, m + 12) for e in (0, 0.004))
        return filtro(np.tanh(x * 1.4), 110, 3300, MR) * np.minimum(1, t / 0.004) * np.minimum(1, (d - t) / 0.02) * np.exp(-t / (d * 2)) * g
    for c in range(24):
        b = pr[c % 8]; intro = c < 4; quebra = 16 <= c < 20
        if not intro or c >= 2:
            for q in (0, 0.5, 2.25, 2.5) if c % 2 else (0, 1.5, 2.5): f.poe(c * 4 + q, bumbo(52, 0.12), 0.8)
            for q in (1, 3): f.poe(c * 4 + q, caixa(7, 0.12), 0.62)
        for k in range(8): f.poe(c * 4 + k * 0.5, chimbal(0.09 if quebra else 0.035), 0.17 if k % 2 == 0 else 0.1, 0.35)
        if c % 8 == 0: f.poe(c * 4, chimbal(0.09, 5) , 0.6, -0.3)
        for k in range(8):
            f.poe(c * 4 + k * 0.5, baixo(b - 12 + (12 if k == 7 else 0), 0.24, "serra"), 0.42)
            if not quebra: f.poe(c * 4 + k * 0.5, guita(b, 0.22 if k % 4 else 0.3), 0.2 if k % 4 else 0.3, -0.45)
        if quebra:
            for q, m in ((0, 0), (2, 3)): f.poe(c * 4 + q, guita(b + m, 1.0), 0.32, 0.45)
        if c >= 8:
            fr = [(0, 76, .5), (.5, 79, .5), (1, 83, 1), (2, 81, .5), (2.5, 79, .5), (3, 74, 1)] if c % 4 == 0 else [(0, 76, 1.5), (1.5, 74, .5), (2, 71, 1.5)] if c % 4 == 1 else \
                 [(0, 79, .75), (.75, 81, .75), (1.5, 83, 1), (2.5, 86, 1.5)] if c % 4 == 2 else [(0, 83, 1), (1, 81, .5), (1.5, 78, .5), (2, 76, 2)]
            for q, m, d in fr: f.poe(c * 4 + q, serra(m - 12, d * f.b * 0.95, 3200, 0.008, 0.006), 0.26, 0.2)
    f.fecha("radio_sucata", 0.18, 0.75, 9500)


def tema():
    """Tema do menu: fim de tarde na orla."""
    f = Faixa(96, 16)
    ac = [([57, 60, 64, 69], 33), ([53, 57, 60, 65], 41), ([48, 55, 60, 64], 36), ([55, 59, 62, 67], 43), ([57, 60, 64, 72], 33), ([53, 57, 64, 69], 41), ([50, 57, 62, 65], 38), ([52, 56, 62, 68], 40)]
    for c in range(16):
        a, b = ac[c % 8]
        for m in a: f.poe(c * 4, serra(m, 4 * f.b * 0.98, 900 if c < 8 else 1500, 0.4), 0.11, -0.2)
        for k in range(8): f.poe(c * 4 + k * 0.5, corda([a[0], a[2], a[3], a[1] + 12, a[2], a[3], a[1] + 12, a[2]][k], 0.9, 0.6, k), 0.24, 0.35 if k % 2 else -0.35)
        f.poe(c * 4, baixo(b, 1.3), 0.5); f.poe(c * 4 + 2.5, baixo(b, 0.7), 0.4)
        if c >= 4:
            for q in (0, 2.5): f.poe(c * 4 + q, bumbo(48, 0.16), 0.55)
            for q in (1, 3): f.poe(c * 4 + q, caixa(9, 0.06), 0.24)
            for k in range(16): f.poe(c * 4 + k * 0.25, ganza(k), 0.09 if k % 4 == 2 else 0.045, 0.4)
            for q, fr in ((0.75, 180), (1.75, 220), (3.25, 160), (3.5, 200)): f.poe(c * 4 + q, tambor(fr), 0.18, -0.4)
    mel = [(16, 76, 1.5), (17.5, 79, .5), (18, 81, 2), (20, 79, 1), (21, 77, 1), (22, 76, 2), (24, 72, 1.5), (25.5, 74, .5), (26, 76, 2), (28, 74, 1), (29, 71, 3),
           (32, 81, 1.5), (33.5, 84, .5), (34, 88, 2), (36, 86, 1), (37, 84, 1), (38, 81, 2), (40, 79, 1), (41, 76, 1), (42, 79, 2), (44, 77, 1), (45, 74, 1), (46, 76, 2),
           (48, 81, 2), (50, 79, 1), (51, 76, 1), (52, 77, 2), (54, 74, 2), (56, 72, 1), (57, 74, 1), (58, 76, 2), (60, 68, 2), (62, 71, 2)]
    for q, m, d in mel: f.poe(q, sopro(m, d * f.b * 0.96) + 0.5 * serra(m, d * f.b * 0.96, 1800), 0.2, 0.1)
    f.fecha("tema", 0.28, 0.75, 9000)


if __name__ == "__main__":
    os.makedirs(AQUI, exist_ok=True)
    tarefas = [motores, sfx, onda_mansa, dende_fm, sucata_fm, tema]
    with ProcessPoolExecutor(4) as ex:
        for t, r in [(t, ex.submit(t)) for t in tarefas]:
            r.result(); print("ok", t.__name__)
