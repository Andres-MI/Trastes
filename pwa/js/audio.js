// Contexto de audio compartido y utilidades musicales
let ctx = null;

export function getCtx() {
  if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)({ latencyHint: 'interactive' });
  if (ctx.state === 'suspended') ctx.resume();
  return ctx;
}

const NAMES = {
  latin: ['Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si'],
  en: ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'],
};

export const midiToFreq = (m, a4 = 440) => a4 * Math.pow(2, (m - 69) / 12);
export const freqToMidi = (f, a4 = 440) => 69 + 12 * Math.log2(f / a4);
export const noteName = (m, notation = 'latin') => NAMES[notation][((m % 12) + 12) % 12];
export const noteOctave = (m) => Math.floor(m / 12) - 1;

// Tono de referencia tipo cuerda pulsada (audible incluso en altavoces de móvil para notas graves)
export function playReference(midi, a4) {
  const c = getCtx();
  const t = c.currentTime;
  const f = midiToFreq(midi, a4);
  const osc = c.createOscillator();
  const lp = c.createBiquadFilter();
  const g = c.createGain();
  osc.type = 'sawtooth';
  osc.frequency.value = f;
  lp.type = 'lowpass';
  lp.frequency.setValueAtTime(Math.max(f * 8, 1200), t);
  lp.frequency.exponentialRampToValueAtTime(Math.max(f * 2, 300), t + 1.5);
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(0.35, t + 0.01);
  g.gain.exponentialRampToValueAtTime(0.0001, t + 2.2);
  osc.connect(lp).connect(g).connect(c.destination);
  osc.start(t);
  osc.stop(t + 2.3);
}

// Mantener pantalla encendida mientras se usa
let wakeLock = null;
export async function keepAwake(on) {
  try {
    if (on && 'wakeLock' in navigator && !wakeLock) {
      wakeLock = await navigator.wakeLock.request('screen');
      wakeLock.addEventListener('release', () => (wakeLock = null));
    } else if (!on && wakeLock) {
      await wakeLock.release();
      wakeLock = null;
    }
  } catch { /* no soportado o denegado */ }
}
