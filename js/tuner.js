// Detección de tono con el algoritmo YIN (de Cheveigné & Kawahara, 2002)
import { getCtx } from './audio.js';

const MIN_F = 25;     // por debajo del Si0 del bajo de 5 cuerdas (30,9 Hz)
const MAX_F = 1400;   // traste 24 de la cuerda aguda de guitarra ≈ 1319 Hz
const THRESHOLD = 0.12;
const RMS_GATE = 0.008;

export function yin(buf, sr) {
  const W = buf.length >> 1;
  const tauMin = Math.max(2, Math.floor(sr / MAX_F));
  const tauMax = Math.min(W - 1, Math.floor(sr / MIN_F));
  const d = new Float32Array(tauMax + 2);

  // Función diferencia
  for (let tau = 1; tau <= tauMax + 1; tau++) {
    let s = 0;
    for (let j = 0; j < W; j++) {
      const x = buf[j] - buf[j + tau];
      s += x * x;
    }
    d[tau] = s;
  }
  // Diferencia normalizada acumulada
  d[0] = 1;
  let run = 0;
  for (let tau = 1; tau <= tauMax + 1; tau++) {
    run += d[tau];
    d[tau] = run ? (d[tau] * tau) / run : 1;
  }
  // Primer mínimo bajo el umbral (evita errores de octava)
  let t = -1;
  for (let tau = tauMin; tau <= tauMax; tau++) {
    if (d[tau] < THRESHOLD) {
      while (tau + 1 <= tauMax && d[tau + 1] < d[tau]) tau++;
      t = tau;
      break;
    }
  }
  if (t < 0) return null;
  // Interpolación parabólica para precisión sub-muestra
  const a = d[t - 1], b = d[t], c = d[t + 1];
  const den = a + c - 2 * b;
  const tf = den ? t + (a - c) / (2 * den) : t;
  return { freq: sr / tf, clarity: 1 - b };
}

export class Tuner {
  constructor(onPitch) {
    this.onPitch = onPitch; // callback(freq | null)
    this.running = false;
    this.history = [];
  }

  async start() {
    const ctx = getCtx();
    this.stream = await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false },
    });
    this.src = ctx.createMediaStreamSource(this.stream);
    // Paso bajo: atenúa armónicos agudos que confunden la detección
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 1500;
    this.analyser = ctx.createAnalyser();
    this.analyser.fftSize = 4096; // ≈85 ms a 48 kHz: suficiente para el Si grave del bajo
    this.src.connect(lp).connect(this.analyser);
    this.buf = new Float32Array(this.analyser.fftSize);
    this.sr = ctx.sampleRate;
    this.running = true;
    this.timer = setInterval(() => this._tick(), 50);
  }

  stop() {
    this.running = false;
    clearInterval(this.timer);
    this.stream?.getTracks().forEach((t) => t.stop());
    this.src?.disconnect();
    this.history = [];
  }

  _tick() {
    this.analyser.getFloatTimeDomainData(this.buf);
    let rms = 0;
    for (let i = 0; i < this.buf.length; i++) rms += this.buf[i] * this.buf[i];
    rms = Math.sqrt(rms / this.buf.length);
    if (rms < RMS_GATE) return this.onPitch(null);

    const r = yin(this.buf, this.sr);
    if (!r) return this.onPitch(null);

    // Suavizado con mediana; si la nota cambia más de un semitono, se reinicia
    const med = this._median();
    if (med && Math.abs(12 * Math.log2(r.freq / med)) > 1) this.history = [];
    this.history.push(r.freq);
    if (this.history.length > 5) this.history.shift();
    this.onPitch(this._median());
  }

  _median() {
    if (!this.history.length) return null;
    const s = [...this.history].sort((a, b) => a - b);
    return s[s.length >> 1];
  }
}
