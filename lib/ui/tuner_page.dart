import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/music.dart';
import '../services/audio_engine.dart';
import '../services/prefs.dart';
import '../services/tuner_service.dart';
import 'theme.dart';

class TunerPage extends StatefulWidget {
  final TunerService tuner;
  final Prefs prefs;
  const TunerPage({super.key, required this.tuner, required this.prefs});

  @override
  State<TunerPage> createState() => _TunerPageState();
}

class _TunerPageState extends State<TunerPage> {
  late Tuning _tuning = tuningById(widget.prefs.tuningId);
  late double _a4 = widget.prefs.a4;
  late Notation _notation = widget.prefs.notation;
  String? _error;

  TunerService get tuner => widget.tuner;

  Future<void> _toggle() async {
    setState(() => _error = null);
    try {
      tuner.running ? await tuner.stop() : await tuner.start();
    } catch (e) {
      setState(() => _error = 'No se pudo acceder al micrófono: $e');
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: [
      const SectionTitle('Afinador'),
      DropdownButtonFormField<String>(
        initialValue: _tuning.id,
        isExpanded: true,
        decoration: _boxDecoration(),
        items: [
          for (final t in tunings)
            DropdownMenuItem(
              value: t.id,
              child: Text('${t.group} · ${t.name}', overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) => setState(() {
          _tuning = tuningById(id!);
          widget.prefs.tuningId = id;
        }),
      ),
      ListenableBuilder(listenable: tuner, builder: (_, _) => _display()),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _toggle,
        icon: ListenableBuilder(listenable: tuner, builder: (_, _) => Icon(tuner.running ? Icons.stop : Icons.mic)),
        label: ListenableBuilder(
          listenable: tuner,
          builder: (_, _) => Text(tuner.running ? 'Parar' : 'Activar micrófono'),
        ),
      ),
      const SizedBox(height: 20),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('La4', style: TextStyle(color: muted)),
              NumberStepper(
                value: _a4.round(),
                min: 415,
                max: 466,
                suffix: ' Hz',
                onChanged: (v) => setState(() {
                  _a4 = v.toDouble();
                  widget.prefs.a4 = _a4;
                }),
              ),
            ],
          ),
          SegmentedButton<Notation>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Notation.latin, label: Text('Do Re')),
              ButtonSegment(value: Notation.english, label: Text('C D')),
            ],
            selected: {_notation},
            onSelectionChanged: (s) => setState(() {
              _notation = s.first;
              widget.prefs.notation = _notation;
            }),
          ),
        ],
      ),
    ],
  );

  Widget _display() {
    final f = tuner.freq;
    final r = f == null ? null : PitchReading.from(f, _tuning, _a4);
    final inTune = r?.noteInTune ?? false;
    final color = inTune ? ok : Colors.white;
    final hint =
        _error ??
        (r != null
            ? r.hint(_notation)
            : tuner.running
            ? 'Toca una cuerda…'
            : 'Activa el micrófono y toca una cuerda');

    return Column(
      children: [
        AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: r == null || tuner.idle ? 0.35 : 1,
          child: Column(
            children: [
              const SizedBox(height: 16),
              SizedBox(
                height: 96,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      r == null ? '–' : noteName(r.nearestNote, _notation),
                      style: TextStyle(fontSize: 80, fontWeight: FontWeight.w700, height: 1, color: color),
                    ),
                    if (r != null)
                      Text('${noteOctave(r.nearestNote)}', style: const TextStyle(fontSize: 26, color: muted)),
                  ],
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(end: (r?.cents ?? 0).clamp(-50, 50).toDouble()),
                duration: const Duration(milliseconds: 120),
                builder: (_, cents, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    width: 320,
                    height: 140,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(size: const Size(260, 140), painter: _GaugePainter(cents, inTune)),
                        // Notas vecinas: el extremo izquierdo del arco va hacia la anterior, el derecho hacia la siguiente
                        if (r != null) ...[
                          Positioned(left: 0, bottom: 0, child: _neighbor(r.nearestNote - 1, 'más grave', true)),
                          Positioned(right: 0, bottom: 0, child: _neighbor(r.nearestNote + 1, 'más aguda', false)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                r == null
                    ? '±0 cents · — Hz'
                    : '${r.cents > 0
                          ? '+'
                          : r.cents == 0
                          ? '±'
                          : ''}${r.cents} cents · ${r.freq.toStringAsFixed(1)} Hz',
                style: const TextStyle(color: muted, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 16,
            color: _error != null
                ? warn
                : (r?.stringInTune ?? false)
                ? ok
                : Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [for (final (i, m) in _tuning.notes.indexed) _stringButton(i, m, r)],
        ),
        const SizedBox(height: 6),
        const Text('Pulsa una cuerda para oír su nota de referencia.', style: TextStyle(color: muted, fontSize: 13)),
      ],
    );
  }

  Widget _neighbor(int midi, String caption, bool left) => SizedBox(
    width: 76,
    child: Column(
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (left) const Icon(Icons.arrow_left, color: muted, size: 22),
              Text(
                noteLabel(midi, _notation),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: muted),
              ),
              if (!left) const Icon(Icons.arrow_right, color: muted, size: 22),
            ],
          ),
        ),
        Text(caption, style: const TextStyle(fontSize: 11, color: muted)),
      ],
    ),
  );

  Widget _stringButton(int i, int midi, PitchReading? r) {
    final active = r != null && !tuner.idle && r.targetString == midi;
    final good = active && r.stringInTune;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => AudioEngine.instance.playReference(midi, _a4),
      child: Container(
        width: 52,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: good ? const Color(0xFF183324) : panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: good
                ? ok
                : active
                ? accent
                : line,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Text('${_tuning.notes.length - i}', style: const TextStyle(fontSize: 10, color: muted)),
            Text(noteName(midi, _notation), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text('${noteOctave(midi)}', style: const TextStyle(fontSize: 10, color: muted)),
          ],
        ),
      ),
    );
  }

  InputDecoration _boxDecoration() => InputDecoration(
    filled: true,
    fillColor: panel,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: line),
    ),
  );
}

/// Arco de -50 a +50 cents con aguja.
class _GaugePainter extends CustomPainter {
  final double cents;
  final bool inTune;
  _GaugePainter(this.cents, this.inTune);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height - 6);
    final radius = size.width / 2 - 10;
    const sweep = math.pi / 2; // ±45°
    const start = -math.pi / 2 - sweep / 2;
    final rect = Rect.fromCircle(center: c, radius: radius);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: 2 * math.pi + start,
        endAngle: 2 * math.pi + start + sweep,
        colors: [warn, accent, ok, ok, accent, warn],
        stops: [0, .38, .46, .54, .62, 1],
        transform: GradientRotation(0),
      ).createShader(rect);
    canvas.drawArc(rect, start, sweep, false, arc);

    // Marca del centro
    final top = c + Offset(0, -radius - 12);
    canvas.drawLine(
      top,
      top + const Offset(0, 20),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2,
    );

    // Aguja
    final angle = -math.pi / 2 + cents / 50 * sweep / 2;
    final tip = c + Offset(math.cos(angle), math.sin(angle)) * (radius + 4);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = inTune ? ok : Colors.white
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 6, Paint()..color = inTune ? ok : Colors.white);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.cents != cents || old.inTune != inTune;
}
