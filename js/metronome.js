// Metrónomo con programación anticipada sobre el reloj de audio (sin desfase)
import { getCtx } from './audio.js';

// Posiciones de cada golpe dentro de un pulso (0 = inicio, 1 = siguiente pulso)
export const PATTERNS = [
  { id: 'q', name: 'Negra', at: [0] },
  { id: '8', name: 'Corcheas', at: [0, 1 / 2] },
  { id: '3', name: 'Tresillos', at: [0, 1 / 3, 2 / 3] },
  { id: '16', name: 'Semicorcheas', at: [0, 1 / 4, 1 / 2, 3 / 4] },
  { id: '5', name: 'Quintillos', at: [0, 1 / 5, 2 / 5, 3 / 5, 4 / 5] },
  { id: '6', name: 'Seisillos', at: [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6] },
  { id: 'dot', name: 'Corchea con puntillo + semicorchea', at: [0, 3 / 4] },
  { id: 'gal', name: 'Corchea + 2 semicorcheas', at: [0, 1 / 2, 3 / 4] },
  { id: 'galr', name: '2 semicorcheas + corchea', at: [0, 1 / 4, 1 / 2] },
  { id: 'syn', name: 'Semicorchea-corchea-semicorchea', at: [0, 1 / 4, 3 / 4] },
  { id: 'shuf', name: 'Shuffle (tresillo 1ª + 3ª)', at: [0, 2 / 3] },
  { id: 'swing', name: 'Swing ajustable', at: null },
];

// Compases: grupos marcan dónde van acentos secundarios
export const SIGNATURES = [
  { id: '1/4', beats: 1 }, { id: '2/4', beats: 2 }, { id: '3/4', beats: 3 }, { id: '4/4', beats: 4 },
  { id: '5/4', beats: 5, groups: [3, 2] }, { id: '6/4', beats: 6, groups: [3, 3] }, { id: '7/4', beats: 7, groups: [4, 3] },
  { id: '2/2', beats: 2 }, { id: '3/8', beats: 3 }, { id: '5/8', beats: 5, groups: [3, 2] },
  { id: '6/8', beats: 6, groups: [3, 3] }, { id: '7/8', beats: 7, groups: [2, 2, 3] },
  { id: '9/8', beats: 9, groups: [3, 3, 3] }, { id: '12/8', beats: 12, groups: [3, 3, 3, 3] },
];

// Niveles: 3 acento fuerte, 2 acento, 1 normal, 0 silencio
export function defaultAccents(sig) {
  const a = new Array(sig.beats).fill(1);
  if (sig.groups) {
    let i = 0;
    for (const g of sig.groups) { a[i] = 2; i += g; }
  }
  a[0] = 3;
  return a;
}

export class Metronome {
  constructor() {
    this.bpm = 100;
    this.accents = [3, 1, 1, 1];
    this.pattern = [0];
    this.swing = 0.67;
    this.patternId = 'q';
    this.sound = 'click';
    this.volume = 0.8;
    this.subVolume = 0.5;
    this.trainer = { on: false, step: 5, bars: 4, max: 160 };
    this.gap = { on: false, play: 3, mute: 1 };
    this.playing = false;
    this.queue = [];      // pulsos programados, para la parte visual
    this.onBpm = null;    // callback cuando el entrenador cambia el tempo
  }

  get beats() { return this.accents.length; }

  setPattern(id) {
    this.patternId = id;
    const p = PATTERNS.find((x) => x.id === id);
    this.pattern = p.at ?? [0, this.swing];
  }

  setSwing(v) {
    this.swing = v;
    if (this.patternId === 'swing') this.pattern = [0, v];
  }

  start() {
    const ctx = (this.ctx = getCtx());
    this.master = ctx.createGain();
    this.master.connect(ctx.destination);
    this.beatIndex = 0;
    this.barCount = 0;
    this.barMuted = false;
    this.nextBeatTime = ctx.currentTime + 0.08;
    this.queue = [];
    this.playing = true;
    this._schedule();
    this.timer = setInterval(() => this._schedule(), 25);
  }

  stop() {
    this.playing = false;
    clearInterval(this.timer);
    // Desconectar el bus maestro silencia al instante lo ya programado
    this.master?.disconnect();
    this.queue = [];
  }

  _schedule() {
    const ctx = this.ctx;
    while (this.nextBeatTime < ctx.currentTime + 0.15) {
      if (this.beatIndex >= this.beats) this.beatIndex = 0;
      if (this.beatIndex === 0) this._newBar();
      const T = this.nextBeatTime;
      const D = 60 / this.bpm;
      const level = this.accents[this.beatIndex];
      if (!this.barMuted) {
        this.pattern.forEach((pos, i) => {
          if (i === 0) { if (level > 0) this._click(T, level, this.volume); }
          else if (this.subVolume > 0) this._click(T + pos * D, 0, this.volume * this.subVolume);
        });
      }
      this.queue.push({ time: T, beat: this.beatIndex, muted: this.barMuted });
      this.nextBeatTime += D;
      this.beatIndex = (this.beatIndex + 1) % this.beats;
    }
  }

  _newBar() {
    const t = this.trainer;
    if (t.on && this.barCount > 0 && this.barCount % t.bars === 0 && this.bpm < t.max) {
      this.bpm = Math.min(t.max, this.bpm + t.step);
      this.onBpm?.(this.bpm);
    }
    const g = this.gap;
    const cycle = g.play + g.mute;
    this.barMuted = g.on && cycle > 0 && this.barCount % cycle >= g.play;
    this.barCount++;
  }

  _click(t, level, vol) {
    const ctx = this.ctx;
    const freq = [700, 1000, 1400, 1900][level];
    const g = ctx.createGain();
    g.connect(this.master);
    let src, dur;

    if (this.sound === 'wood') {
      dur = 0.06;
      src = ctx.createBufferSource();
      src.buffer = noiseBuffer(ctx);
      const bp = ctx.createBiquadFilter();
      bp.type = 'bandpass';
      bp.frequency.value = freq * 1.2;
      bp.Q.value = 12;
      src.connect(bp).connect(g);
      vol *= 4; // el filtro estrecho resta mucho volumen
    } else {
      dur = this.sound === 'beep' ? 0.08 : 0.03;
      src = ctx.createOscillator();
      src.type = this.sound === 'beep' ? 'sine' : 'triangle';
      src.frequency.value = freq;
      src.connect(g);
    }
    g.gain.setValueAtTime(0.0001, t);
    g.gain.linearRampToValueAtTime(Math.max(vol, 0.0002), t + 0.002);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.start(t);
    src.stop(t + dur + 0.02);
  }
}

let noise = null;
function noiseBuffer(ctx) {
  if (noise) return noise;
  noise = ctx.createBuffer(1, ctx.sampleRate * 0.1, ctx.sampleRate);
  const d = noise.getChannelData(0);
  for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  return noise;
}

export function tempoName(bpm) {
  if (bpm < 60) return 'Largo';
  if (bpm < 66) return 'Larghetto';
  if (bpm < 76) return 'Adagio';
  if (bpm < 108) return 'Andante';
  if (bpm < 120) return 'Moderato';
  if (bpm < 168) return 'Allegro';
  if (bpm < 200) return 'Presto';
  return 'Prestissimo';
}
