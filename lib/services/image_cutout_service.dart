import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;

/// Servicio en Dart puro (`dart:ui`) para descargar diseños, quitarles el fondo
/// mediante inundación desde bordes (Flood-Fill) y aplicar acabado tipo vector/serigrafía.
class ImageCutoutService {
  /// Descarga los bytes de una imagen remota usando respaldo de proxy CORS (`wsrv.nl`) para Flutter Web.
  Future<Uint8List> fetchImageBytes({
    required String primaryUrl,
    String? fallbackUrl,
  }) async {
    final candidates = <String>[
      if (fallbackUrl != null && fallbackUrl.isNotEmpty) fallbackUrl,
      primaryUrl,
      'https://wsrv.nl/?url=${Uri.encodeComponent(primaryUrl)}&output=png',
      if (fallbackUrl != null && fallbackUrl.isNotEmpty)
        'https://wsrv.nl/?url=${Uri.encodeComponent(fallbackUrl)}&output=png',
    ];

    for (final url in candidates) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          return response.bodyBytes;
        }
      } catch (_) {
        // Continúa con el siguiente candidato si hay bloqueo CORS o timeout.
      }
    }

    throw Exception('No fue posible leer los píxeles de la imagen seleccionada.');
  }

  /// Procesa los bytes de una imagen aplicando:
  /// - `removeBackground`: elimina el fondo exterior (blanco, sólido o cuadrícula falsa PNG) sin borrar detalles internos.
  /// - `vectorEffect`: intensifica contraste y cuantiza tonos para dar aspecto de serigrafía/vector nítido.
  /// - `tolerance`: sensibilidad de detección de fondo (20 a 85).
  Future<Uint8List> processDesignBytes(
    Uint8List sourceBytes, {
    required bool removeBackground,
    required bool vectorEffect,
    double tolerance = 46.0,
  }) async {
    if (!removeBackground && !vectorEffect) {
      return sourceBytes;
    }

    // Decodifica a un tamaño óptimo (máx 600 px) para que el procesamiento sea instantáneo en Web y Móvil.
    final codec = await ui.instantiateImageCodec(
      sourceBytes,
      targetWidth: 560,
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final width = image.width;
    final height = image.height;

    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (byteData == null) return sourceBytes;

    final pixels = Uint8List.fromList(byteData.buffer.asUint8List());

    if (removeBackground) {
      _applyBorderFloodCutout(
        pixels,
        width: width,
        height: height,
        tolerance: tolerance,
      );
    }

    if (vectorEffect) {
      _applyVectorScreenPrintFilter(pixels, width: width, height: height);
    }

    // Vuelve a codificar el buffer RGBA procesado como PNG transparente.
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final outImage = await completer.future;
    final pngData = await outImage.toByteData(format: ui.ImageByteFormat.png);
    outImage.dispose();

    return pngData != null ? pngData.buffer.asUint8List() : sourceBytes;
  }

  /// Detecta el color (o par de colores de cuadrícula) dominante en los bordes
  /// y ejecuta BFS Flood-Fill con suavizado de bordes (anti-aliasing).
  void _applyBorderFloodCutout(
    Uint8List rgba, {
    required int width,
    required int height,
    required double tolerance,
  }) {
    int transparentBorderCount = 0;
    int totalBorderCount = 0;
    final Map<int, List<int>> buckets = {};

    void samplePixel(int x, int y) {
      totalBorderCount++;
      final i = (y * width + x) * 4;
      final a = rgba[i + 3];
      if (a < 40) {
        transparentBorderCount++;
        return;
      }
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      // Agrupa colores similares en cubetas de 16 niveles por canal
      final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
      final entry = buckets.putIfAbsent(key, () => [0, 0, 0, 0]);
      entry[0] += 1;
      entry[1] += r;
      entry[2] += g;
      entry[3] += b;
    }

    for (int x = 0; x < width; x++) {
      samplePixel(x, 0);
      samplePixel(x, height - 1);
    }
    for (int y = 1; y < height - 1; y++) {
      samplePixel(0, y);
      samplePixel(width - 1, y);
    }

    // Si la imagen ya viene con fondo transparente real (>20% del borde transparente), se respeta tal cual.
    if (totalBorderCount > 0 &&
        (transparentBorderCount / totalBorderCount) > 0.20) {
      return;
    }

    if (buckets.isEmpty) return;

    // Ordena las cubetas del borde de mayor a menor frecuencia
    final sorted = buckets.values.toList()
      ..sort((a, b) => b[0].compareTo(a[0]));

    final List<List<int>> bgColors = [];
    final primary = sorted.first;
    bgColors.add([
      primary[1] ~/ primary[0],
      primary[2] ~/ primary[0],
      primary[3] ~/ primary[0],
    ]);

    // Soporte para fondos de "falsa transparencia" (cuadrícula gris/blanca común en Google Imágenes)
    if (sorted.length > 1 && sorted[1][0] > totalBorderCount * 0.12) {
      final sec = sorted[1];
      final sr = sec[1] ~/ sec[0];
      final sg = sec[2] ~/ sec[0];
      final sb = sec[3] ~/ sec[0];
      final maxDiff =
          math.max((sr - sg).abs(), math.max((sg - sb).abs(), (sr - sb).abs()));
      if (maxDiff < 25) {
        bgColors.add([sr, sg, sb]);
      }
    }

    double minColorDist(int r, int g, int b) {
      double best = 999999;
      for (final bg in bgColors) {
        final dr = (r - bg[0]).toDouble();
        final dg = (g - bg[1]).toDouble();
        final db = (b - bg[2]).toDouble();
        final dist = math.sqrt(dr * dr + dg * dg + db * db);
        if (dist < best) best = dist;
      }
      return best;
    }

    final totalPixels = width * height;
    final visited = Uint8List(totalPixels);
    final isBg = Uint8List(totalPixels);
    final queue = Queue<int>();

    void tryEnqueue(int x, int y) {
      final idx = y * width + x;
      if (visited[idx] == 1) return;
      visited[idx] = 1;

      final p = idx * 4;
      final a = rgba[p + 3];
      if (a < 20 || minColorDist(rgba[p], rgba[p + 1], rgba[p + 2]) <= tolerance) {
        isBg[idx] = 1;
        queue.add(idx);
      }
    }

    for (int x = 0; x < width; x++) {
      tryEnqueue(x, 0);
      tryEnqueue(x, height - 1);
    }
    for (int y = 0; y < height; y++) {
      tryEnqueue(0, y);
      tryEnqueue(width - 1, y);
    }

    const dx = [1, -1, 0, 0];
    const dy = [0, 0, 1, -1];

    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      final cx = cur % width;
      final cy = cur ~/ width;

      for (int d = 0; d < 4; d++) {
        final nx = cx + dx[d];
        final ny = cy + dy[d];
        if (nx >= 0 && nx < width && ny >= 0 && ny < height) {
          tryEnqueue(nx, ny);
        }
      }
    }

    // Borra píxeles de fondo y suaviza la frontera inmediata para evitar bordes dentados
    final featherMax = tolerance * 1.45;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final idx = y * width + x;
        final p = idx * 4;
        if (isBg[idx] == 1) {
          rgba[p + 3] = 0;
        } else {
          bool touchesBg = false;
          for (int d = 0; d < 4; d++) {
            final nx = x + dx[d];
            final ny = y + dy[d];
            if (nx >= 0 &&
                nx < width &&
                ny >= 0 &&
                ny < height &&
                isBg[ny * width + nx] == 1) {
              touchesBg = true;
              break;
            }
          }
          if (touchesBg) {
            final dist = minColorDist(rgba[p], rgba[p + 1], rgba[p + 2]);
            if (dist < featherMax) {
              final factor = ((dist - tolerance * 0.65) /
                      (featherMax - tolerance * 0.65))
                  .clamp(0.15, 1.0);
              rgba[p + 3] = (rgba[p + 3] * factor).round().clamp(0, 255);
            }
          }
        }
      }
    }
  }

  /// Realza contraste, saturación y cuantiza sutilmente los tonos para simular
  /// tinta de serigrafía / ilustración vectorizada sobre tela.
  void _applyVectorScreenPrintFilter(
    Uint8List rgba, {
    required int width,
    required int height,
  }) {
    const double contrast = 1.22;
    const int levels = 12;
    const double step = 255.0 / (levels - 1);

    for (int i = 0; i < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 15) continue;

      double r = rgba[i].toDouble();
      double g = rgba[i + 1].toDouble();
      double b = rgba[i + 2].toDouble();

      // 1. Aumento ligero de saturación
      final lum = 0.299 * r + 0.587 * g + 0.114 * b;
      r = lum + (r - lum) * 1.20;
      g = lum + (g - lum) * 1.20;
      b = lum + (b - lum) * 1.20;

      // 2. Curva de contraste centrada
      r = ((r - 128.0) * contrast + 128.0).clamp(0.0, 255.0);
      g = ((g - 128.0) * contrast + 128.0).clamp(0.0, 255.0);
      b = ((b - 128.0) * contrast + 128.0).clamp(0.0, 255.0);

      // 3. Cuantización suave (posterización estilo ilustración vectorial) mezclada al 65%
      final qr = (r / step).round() * step;
      final qg = (g / step).round() * step;
      final qb = (b / step).round() * step;

      rgba[i] = (r * 0.35 + qr * 0.65).round().clamp(0, 255);
      rgba[i + 1] = (g * 0.35 + qg * 0.65).round().clamp(0, 255);
      rgba[i + 2] = (b * 0.35 + qb * 0.65).round().clamp(0, 255);
    }
  }
}
