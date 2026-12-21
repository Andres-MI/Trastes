# Trastes

Afinador y metrónomo para guitarra y bajo. Es una PWA: funciona sin conexión, se instala en el móvil y no necesita compilación.

## Funciones
**Afinador**
- Detección con el algoritmo YIN, de 25 a 1400 Hz (del Si grave del bajo de 5 cuerdas al traste 24 de la guitarra)
- Afinaciones: guitarra (estándar, Drop D, Mi♭, Re, Drop C, Open G, Open D, DADGAD, 7 cuerdas), bajo de 4/5/6 cuerdas, ukelele
- Indica la cuerda objetivo y cuántos semitonos subir o bajar
- Tono de referencia por cuerda, La4 configurable y notación Do-Re-Mi o C-D-E

**Metrónomo**
- 20–300 BPM, tap tempo y barra espaciadora en escritorio
- Compases simples y de amalgama (5/8, 7/8, 9/8, 12/8…) con acentos editables
- Figuras: corcheas, tresillos, semicorcheas, quintillos, seisillos, galopes, puntillo, shuffle y swing ajustable
- Entrenador de velocidad y compases en silencio

## Probar en local
```
python3 -m http.server 8000
```
Abre http://localhost:8000. El micrófono solo funciona con HTTPS o en localhost.

## Publicar
- **GitHub Pages:** Settings → Pages → rama `main`, carpeta raíz.
- **APK:** con la web ya publicada, usa https://www.pwabuilder.com o Bubblewrap para generar el APK o AAB.
- Al publicar cambios, sube `VERSION` en `sw.js`.
