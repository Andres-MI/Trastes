import 'package:material_ui/material_ui.dart';

const bg = Color(0xFF121418);
const panel = Color(0xFF1C1F26);
const line = Color(0xFF2C313B);
const muted = Color(0xFF8A93A3);
const accent = Color(0xFFF2A63B);
const ok = Color(0xFF3CCF7A);
const warn = Color(0xFFE85D4A);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    primary: accent,
    onPrimary: const Color(0xFF1A1205),
    surface: bg,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF0D0F12)),
    sliderTheme: const SliderThemeData(activeTrackColor: accent, thumbColor: accent),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        foregroundColor: Colors.white,
        side: const BorderSide(color: line),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

/// Título de sección como en la versión web.
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(color: muted, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 1.2),
    ),
  );
}

/// Control numérico compacto: − valor +
class NumberStepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  final String? suffix;
  const NumberStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: value > min ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      SizedBox(
        width: 52,
        child: Text(
          '$value${suffix ?? ''}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: value < max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}
