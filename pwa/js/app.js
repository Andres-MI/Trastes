import { getCtx, freqToMidi, noteName, noteOctave, playReference, keepAwake } from './audio.js';
import { TUNINGS } from './tunings.js';
import { Tuner } from './tuner.js';
import { Metronome, PATTERNS, SIGNATURES, defaultAccents, tempoName } from './metronome.js';

const $ = (id) => document.getElementById(id);
const store = {
  get: (k, d) => { try { return JSON.parse(localStorage.getItem('trastes.' + k)) ?? d; } catch { return d; } },
  set: (k, v) => localStorage.setItem('trastes.' + k, JSON.stringify(v)),
};

/* ---------- Pestañas ---------- */
document.querySelectorAll('.tabs button').forEach((b) =>
  b.addEventListener('click', () => {
    document.querySelectorAll('.tabs button').forEach((x) => x.classList.toggle('active', x === b));
    document.querySelectorAll('.view').forEach((v) => v.classList.toggle('active', v.id === 'view-' + b.dataset.view));
  })
);

/* ---------- Afinador ---------- */
const tunerState = store.get('tuner', { tuning: 'gtr-std', a4: 440, notation: 'latin' });
let tuning = TUNINGS.find((t) => t.id === tunerState.tuning) ?? TUNINGS[0];
let lastPitchAt = 0;

const sel = $('tuning-select');
for (const group of [...new Set(TUNINGS.map((t) => t.group))]) {
  const og = document.createElement('optgroup');
  og.label = group;
  TUNINGS.filter((t) => t.group === group).forEach((t) => og.append(new Option(t.name, t.id)));
  sel.append(og);
}
sel.value = tuning.id;
$('a4').value = tunerState.a4;
$('notation').value = tunerState.notation;

const saveTuner = () => store.set('tuner', tunerState);
const label = (m) => noteName(m, tunerState.notation) + noteOctave(m);

function renderStrings() {
  const box = $('strings');
  box.innerHTML = '';
  tuning.notes.forEach((m, i) => {
    const b = document.createElement('button');
    b.className = 'string';
    b.dataset.midi = m;
    b.innerHTML = `<small>${tuning.notes.length - i}</small>${noteName(m, tunerState.notation)}<sub>${noteOctave(m)}</sub>`;
    b.addEventListener('click', () => playReference(m, tunerState.a4));
    box.append(b);
  });
}
renderStrings();

sel.addEventListener('change', () => {
  tuning = TUNINGS.find((t) => t.id === sel.value);
  tunerState.tuning = tuning.id; saveTuner(); renderStrings();
});
$('a4').addEventListener('change', (e) => {
  tunerState.a4 = Math.min(466, Math.max(415, +e.target.value || 440));
  e.target.value = tunerState.a4; saveTuner();
});
$('notation').addEventListener('change', (e) => { tunerState.notation = e.target.value; saveTuner(); renderStrings(); });

function showPitch(freq) {
  const disp = $('tuner-display');
  if (!freq) {
    // Mantener la última lectura un momento, luego atenuar
    if (performance.now() - lastPitchAt > 1200) disp.classList.add('idle');
    return;
  }
  lastPitchAt = performance.now();
  disp.classList.remove('idle');
  const a4 = tunerState.a4;
  const exact = freqToMidi(freq, a4);
  const nearest = Math.round(exact);
  const cents = Math.round((exact - nearest) * 100);

  $('t-note').textContent = noteName(nearest, tunerState.notation);
  $('t-oct').textContent = noteOctave(nearest);
  $('t-cents').textContent = (cents > 0 ? '+' : cents < 0 ? '' : '±') + cents;
  $('t-hz').textContent = freq.toFixed(1) + ' Hz';
  $('t-needle').style.transform = `rotate(${(Math.max(-50, Math.min(50, cents)) * 0.9)}deg)`;
  const inTune = Math.abs(cents) <= 4;
  disp.classList.toggle('in-tune', inTune);

  // Cuerda objetivo: la más cercana de la afinación elegida
  let target = tuning.notes[0];
  for (const m of tuning.notes) if (Math.abs(exact - m) < Math.abs(exact - target)) target = m;
  const diff = exact - target; // en semitonos
  document.querySelectorAll('.string').forEach((s) => {
    const on = +s.dataset.midi === target;
    s.classList.toggle('active', on);
    s.classList.toggle('in-tune', on && Math.abs(diff) * 100 <= 4);
  });
  const hint = $('t-hint');
  if (Math.abs(diff) * 100 <= 4) hint.textContent = `✔ ${label(target)} afinada`;
  else if (Math.abs(diff) < 0.5) hint.textContent = diff < 0 ? `Sube un poco hacia ${label(target)} ↑` : `Baja un poco hacia ${label(target)} ↓`;
  else {
    const st = Math.round(Math.abs(diff));
    hint.textContent = `${diff < 0 ? 'Sube ↑' : 'Baja ↓'} ~${st} semitono${st > 1 ? 's' : ''} hasta ${label(target)}`;
  }
}

const tuner = new Tuner(showPitch);
$('t-start').addEventListener('click', async () => {
  const btn = $('t-start');
  if (tuner.running) {
    tuner.stop(); keepAwake(metro.playing);
    btn.textContent = '🎤 Activar micrófono';
    $('t-hint').textContent = 'Micrófono desactivado';
    $('tuner-display').classList.add('idle');
    return;
  }
  try {
    await tuner.start(); keepAwake(true);
    btn.textContent = '⏹ Parar';
    $('t-hint').textContent = 'Toca una cuerda…';
  } catch (err) {
    $('t-hint').textContent = 'No se pudo acceder al micrófono: ' + err.message;
  }
});

/* ---------- Metrónomo ---------- */
const metro = new Metronome();
const ms = store.get('metro', {});
const sigSel = $('m-sig'), patSel = $('m-pattern');
SIGNATURES.forEach((s) => sigSel.append(new Option(s.id, s.id)));
PATTERNS.forEach((p) => patSel.append(new Option(p.name, p.id)));

function saveMetro() {
  store.set('metro', {
    bpm: metro.bpm, sig: sigSel.value, accents: metro.accents, pattern: metro.patternId, swing: metro.swing,
    sound: metro.sound, volume: metro.volume, subVolume: metro.subVolume, trainer: metro.trainer, gap: metro.gap,
  });
}

function setBpm(v, save = true) {
  metro.bpm = Math.round(Math.min(300, Math.max(20, v)));
  $('m-bpm').textContent = metro.bpm;
  $('m-slider').value = metro.bpm;
  $('m-tempo-name').textContent = tempoName(metro.bpm);
  if (save) saveMetro();
}
metro.onBpm = (b) => setBpm(b);

function renderBeats() {
  const box = $('m-beats');
  box.innerHTML = '';
  metro.accents.forEach((lvl, i) => {
    const d = document.createElement('button');
    d.className = 'beat lvl' + lvl;
    d.setAttribute('aria-label', `Pulso ${i + 1}`);
    d.textContent = i + 1;
    d.addEventListener('click', () => {
      metro.accents[i] = (lvl + 3) % 4; // 3→2→1→0→3
      renderBeats(); saveMetro();
    });
    box.append(d);
  });
}

function setSignature(id, accents) {
  const sig = SIGNATURES.find((s) => s.id === id) ?? SIGNATURES[3];
  sigSel.value = sig.id;
  metro.accents = accents?.length === sig.beats ? accents : defaultAccents(sig);
  renderBeats();
}

// Cargar ajustes guardados
setSignature(ms.sig ?? '4/4', ms.accents);
metro.setSwing(ms.swing ?? 0.67);
metro.setPattern(ms.pattern ?? 'q');
patSel.value = metro.patternId;
metro.sound = ms.sound ?? 'click';
metro.volume = ms.volume ?? 0.8;
metro.subVolume = ms.subVolume ?? 0.5;
Object.assign(metro.trainer, ms.trainer);
Object.assign(metro.gap, ms.gap);
setBpm(ms.bpm ?? 100, false);

$('m-sound').value = metro.sound;
$('m-vol').value = metro.volume * 100;
$('m-subvol').value = metro.subVolume * 100;
$('m-swing').value = Math.round(metro.swing * 100);
$('m-swing-val').textContent = $('m-swing').value + '%';
$('m-swing-wrap').hidden = metro.patternId !== 'swing';
$('m-tr-on').checked = metro.trainer.on;
$('m-tr-step').value = metro.trainer.step;
$('m-tr-bars').value = metro.trainer.bars;
$('m-tr-max').value = metro.trainer.max;
$('m-gap-on').checked = metro.gap.on;
$('m-gap-play').value = metro.gap.play;
$('m-gap-mute').value = metro.gap.mute;

// Controles
$('m-minus').addEventListener('click', () => setBpm(metro.bpm - 1));
$('m-plus').addEventListener('click', () => setBpm(metro.bpm + 1));
$('m-slider').addEventListener('input', (e) => setBpm(+e.target.value));
sigSel.addEventListener('change', () => { setSignature(sigSel.value); saveMetro(); });
patSel.addEventListener('change', () => {
  metro.setPattern(patSel.value);
  $('m-swing-wrap').hidden = metro.patternId !== 'swing';
  saveMetro();
});
$('m-swing').addEventListener('input', (e) => {
  metro.setSwing(+e.target.value / 100);
  $('m-swing-val').textContent = e.target.value + '%';
  saveMetro();
});
$('m-sound').addEventListener('change', (e) => { metro.sound = e.target.value; saveMetro(); });
$('m-vol').addEventListener('input', (e) => { metro.volume = +e.target.value / 100; saveMetro(); });
$('m-subvol').addEventListener('input', (e) => { metro.subVolume = +e.target.value / 100; saveMetro(); });

const num = (id, min, max) => Math.min(max, Math.max(min, Math.round(+$(id).value) || min));
function readTrainer() {
  metro.trainer = { on: $('m-tr-on').checked, step: num('m-tr-step', 1, 50), bars: num('m-tr-bars', 1, 64), max: num('m-tr-max', 20, 300) };
  metro.gap = { on: $('m-gap-on').checked, play: num('m-gap-play', 1, 32), mute: num('m-gap-mute', 1, 32) };
  saveMetro();
}
['m-tr-on', 'm-tr-step', 'm-tr-bars', 'm-tr-max', 'm-gap-on', 'm-gap-play', 'm-gap-mute']
  .forEach((id) => $(id).addEventListener('change', readTrainer));

// Tap tempo
let taps = [];
$('m-tap').addEventListener('click', () => {
  const now = performance.now();
  taps = taps.filter((t) => now - t < 2500);
  taps.push(now);
  if (taps.length > 6) taps.shift();
  if (taps.length >= 2) {
    const avg = (taps[taps.length - 1] - taps[0]) / (taps.length - 1);
    setBpm(60000 / avg);
  }
});

// Empezar / parar
$('m-play').addEventListener('click', () => {
  if (metro.playing) {
    metro.stop();
    keepAwake(tuner.running);
    $('m-play').textContent = '▶ Empezar';
    document.querySelectorAll('.beat').forEach((b) => b.classList.remove('now'));
  } else {
    metro.start();
    keepAwake(true);
    $('m-play').textContent = '⏹ Parar';
    requestAnimationFrame(drawBeats);
  }
});

// Barra espaciadora para empezar/parar en escritorio
document.addEventListener('keydown', (e) => {
  if (e.code === 'Space' && $('view-metro').classList.contains('active') && !/INPUT|SELECT/.test(e.target.tagName)) {
    e.preventDefault(); $('m-play').click();
  }
});

// Parte visual sincronizada con el reloj de audio
function drawBeats() {
  if (!metro.playing) return;
  const now = getCtx().currentTime;
  let cur = null;
  while (metro.queue.length && metro.queue[0].time <= now) cur = metro.queue.shift();
  if (cur) {
    document.querySelectorAll('.beat').forEach((b, i) => {
      b.classList.toggle('now', i === cur.beat);
      b.classList.toggle('muted-bar', cur.muted);
    });
  }
  requestAnimationFrame(drawBeats);
}

/* ---------- PWA ---------- */
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js');
