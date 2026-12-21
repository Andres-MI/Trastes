# Trastes

Afinador y metrónomo para guitarra y bajo, hecho en Flutter. La versión web anterior (PWA) está en [`pwa/`](pwa/).

## Funciones
**Afinador**
- Detección con el algoritmo YIN, de 25 a 1400 Hz (del Si grave del bajo de 5 cuerdas al traste 24 de la guitarra)
- Afinaciones: guitarra (estándar, Drop D, Mi♭, Re, Drop C, Open G, Open D, DADGAD, 7 cuerdas), bajo de 4/5/6 cuerdas, ukelele
- Indica la cuerda objetivo y cuántos semitonos subir o bajar
- Tono de referencia por cuerda, La4 configurable y notación Do-Re-Mi o C-D-E

**Metrónomo**
- 20–300 BPM y tap tempo
- Compases simples y de amalgama (5/8, 7/8, 9/8, 12/8…) con acentos editables
- Figuras: corcheas, tresillos, semicorcheas, quintillos, seisillos, galopes, puntillo, shuffle y swing ajustable
- Entrenador de velocidad y compases en silencio
- Golpes programados sobre el reloj del motor de audio (`flutter_soloud` + `playScheduled`), para que el tempo no se desfase

## Estructura
```
lib/core/      lógica pura y testeable: detección de tono, ritmo, síntesis de sonidos
lib/services/  audio (SoLoud), micrófono (record) y ajustes guardados
lib/ui/        pantallas
test/          tests unitarios y de interfaz
```

## Conseguir el APK
Cada push a `main` o a `flutter` compila el APK en GitHub Actions: pestaña **Actions → Android APK →** la última ejecución → artefacto **trastes-apk**.
Si creas una etiqueta `v*` (por ejemplo `git tag v0.1.0 && git push --tags`), el APK se adjunta a una release y puedes descargarlo directamente desde el móvil.

El APK está firmado con la clave de depuración. Sirve para instalarlo en tu móvil; para publicarlo en Google Play hará falta una clave propia.

## Desarrollo local
```
flutter pub get
flutter test
flutter run          # con un móvil conectado o un emulador
```
