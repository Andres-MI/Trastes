import 'package:material_ui/material_ui.dart';

import '../core/rhythm.dart';
import '../services/metronome_service.dart';
import 'theme.dart';

class MetronomePage extends StatefulWidget {
  final MetronomeService metro;
  const MetronomePage({super.key, required this.metro});

  @override
  State<MetronomePage> createState() => _MetronomePageState();
}

class _MetronomePageState extends State<MetronomePage> {
  final _taps = <DateTime>[];

  MetronomeService get m => widget.metro;
  MetronomeSettings get s => m.settings;

  void _update(VoidCallback f) {
    f();
    m.changed();
  }

  void _setBpm(num v) => _update(() => s.bpm = v.round().clamp(minBpm, maxBpm));

  void _tap() {
    final now = DateTime.now();
    _taps
      ..removeWhere((t) => now.difference(t).inMilliseconds > 2500)
      ..add(now);
    if (_taps.length > 6) _taps.removeAt(0);
    if (_taps.length >= 2) {
      final avgMs = now.difference(_taps.first).inMilliseconds / (_taps.length - 1);
      _setBpm(60000 / avgMs);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: m,
    builder: (context, _) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const SectionTitle('Metrónomo'),
        _bpmRow(),
        Slider(value: s.bpm.toDouble(), min: minBpm.toDouble(), max: maxBpm.toDouble(), onChanged: _setBpm),
        const SizedBox(height: 8),
        _beats(),
        const SizedBox(height: 6),
        const Text(
          'Toca un pulso para cambiarlo: acento fuerte → acento → normal → silencio',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => m.playing ? m.stop() : m.start(),
                icon: Icon(m.playing ? Icons.stop : Icons.play_arrow),
                label: Text(m.playing ? 'Parar' : 'Empezar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(onPressed: _tap, child: const Text('Tap')),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _dropdown<String>('Compás', s.signatureId, {
          for (final sig in signatures) sig.id: sig.id,
        }, (v) => _update(() => s.setSignature(v))),
        _dropdown<String>('Figura por pulso', s.patternId, {
          for (final p in patterns) p.id: p.name,
        }, (v) => _update(() => s.patternId = v)),
        if (s.patternId == 'swing')
          _sliderRow('Swing ${(s.swing * 100).round()}%', s.swing, 0.5, 0.75, (v) => _update(() => s.swing = v)),
        const SizedBox(height: 8),
        SegmentedButton<ClickSound>(
          segments: [for (final c in ClickSound.values) ButtonSegment(value: c, label: Text(clickSoundNames[c]!))],
          selected: {s.sound},
          onSelectionChanged: (v) => _update(() => s.sound = v.first),
        ),
        const SizedBox(height: 8),
        _sliderRow('Volumen', s.volume, 0, 1, (v) => _update(() => s.volume = v)),
        _sliderRow('Vol. subdivisión', s.subVolume, 0, 1, (v) => _update(() => s.subVolume = v)),
        const SizedBox(height: 8),
        _panel('Entrenador de velocidad', s.trainerOn, (v) => _update(() => s.trainerOn = v), [
          _stepRow('Subir', s.trainerStep, 1, 50, ' BPM', (v) => _update(() => s.trainerStep = v)),
          _stepRow('Cada', s.trainerBars, 1, 64, ' comp.', (v) => _update(() => s.trainerBars = v)),
          _stepRow('Hasta', s.trainerMax, minBpm, maxBpm, ' BPM', (v) => _update(() => s.trainerMax = v)),
        ]),
        _panel('Compases en silencio', s.gapOn, (v) => _update(() => s.gapOn = v), [
          _stepRow('Tocar', s.gapPlay, 1, 32, ' comp.', (v) => _update(() => s.gapPlay = v)),
          _stepRow('Silenciar', s.gapMute, 1, 32, ' comp.', (v) => _update(() => s.gapMute = v)),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Comprueba si mantienes el tempo sin ayuda.', style: TextStyle(color: muted, fontSize: 13)),
          ),
        ]),
      ],
    ),
  );

  Widget _bpmRow() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      _roundButton(Icons.remove, () => _setBpm(s.bpm - 1)),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                '${s.bpm}',
                style: const TextStyle(
                  fontSize: 72,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(tempoName(s.bpm), style: const TextStyle(color: muted)),
            ],
          ),
        ),
      ),
      _roundButton(Icons.add, () => _setBpm(s.bpm + 1)),
    ],
  );

  Widget _roundButton(IconData icon, VoidCallback onTap) => SizedBox(
    width: 60,
    height: 60,
    child: IconButton.outlined(
      onPressed: onTap,
      icon: Icon(icon, size: 28),
      style: IconButton.styleFrom(
        side: const BorderSide(color: line),
        backgroundColor: panel,
      ),
    ),
  );

  Widget _beats() => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [for (var i = 0; i < s.beats; i++) _beat(i)],
  );

  Widget _beat(int i) {
    final lvl = s.accents[i];
    final now = m.playing && m.currentBeat == i;
    final nowColor = m.currentMuted ? line : accent;
    return GestureDetector(
      onTap: () => _update(() => s.accents[i] = (lvl + 3) % 4), // 3→2→1→0→3
      child: AnimatedScale(
        scale: now ? 1.15 : 1,
        duration: const Duration(milliseconds: 50),
        child: Opacity(
          opacity: lvl == 0 && !now ? 0.35 : 1,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: now ? nowColor : (lvl == 3 ? const Color(0xFF3A2A10) : panel),
              border: Border.all(
                width: 2,
                color: lvl == 3
                    ? accent
                    : lvl == 2
                    ? const Color(0xFFA07A3E)
                    : line,
              ),
            ),
            child: Text(
              '${i + 1}',
              style: TextStyle(
                fontSize: 13,
                color: now && !m.currentMuted
                    ? const Color(0xFF1A1205)
                    : lvl >= 2
                    ? Colors.white
                    : muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dropdown<T>(String label, T value, Map<T, String> items, ValueChanged<T> onChanged) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<T>(
      key: ValueKey('$label$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: (v) => onChanged(v as T),
    ),
  );

  Widget _sliderRow(String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(
    children: [
      SizedBox(
        width: 120,
        child: Text(label, style: const TextStyle(color: muted)),
      ),
      Expanded(
        child: Slider(value: value, min: min, max: max, onChanged: onChanged),
      ),
    ],
  );

  Widget _stepRow(String label, int value, int min, int max, String suffix, ValueChanged<int> onChanged) => Row(
    children: [
      Expanded(child: Text(label)),
      NumberStepper(value: value, min: min, max: max, suffix: suffix, onChanged: onChanged),
    ],
  );

  Widget _panel(String title, bool on, ValueChanged<bool> onToggle, List<Widget> children) => Card(
    color: panel,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: line),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            value: on,
            onChanged: onToggle,
          ),
          if (on) ...children,
          if (on) const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
