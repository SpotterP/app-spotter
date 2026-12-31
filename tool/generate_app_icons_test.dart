// Regenera los iconos de lanzador de Android e iOS a partir del símbolo de la marca.
//
// Desde la raíz del proyecto:
//   flutter test tool/generate_app_icons_test.dart
//
// Es un "test" solo porque dart:ui y flutter_svg necesitan el motor de Flutter.
// Vive en tool/ para que `flutter test` no lo ejecute con la suite normal.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

const _simbolo = 'assets/logos/spotter-simbolo.svg';
const _android = 'android/app/src/main/res';
const _ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

// El fondo oscuro de la app (AppColors.darkBg): se ve a través de la S.
const _fondo = ui.Color(0xFF0E0E0C);

// Parte del lienzo que ocupa el diámetro del símbolo.
const _escalaSimbolo = 0.76;

const _densidades = {
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

void main() {
  testWidgets('genera los iconos de la app', (tester) async {
    await tester.runAsync(() async {
      final svg = await vg.loadPicture(
          SvgStringLoader(File(_simbolo).readAsStringSync()), null);

      // Android: cuadrado redondeado con las esquinas transparentes
      for (final entrada in _densidades.entries) {
        final imagen = await _pintar(svg, entrada.value, redondeado: true);
        final png = await imagen.toByteData(format: ui.ImageByteFormat.png);
        File('$_android/mipmap-${entrada.key}/ic_launcher.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
        imagen.dispose();
      }

      // iOS: los que pida Contents.json, a sangre y sin alfa (la máscara la
      // pone el sistema y App Store rechaza el de 1024 si lleva alfa)
      final contenido = jsonDecode(
          File('$_ios/Contents.json').readAsStringSync()) as Map;
      for (final icono in contenido['images'] as List) {
        final puntos = double.parse((icono['size'] as String).split('x').first);
        final escala = int.parse((icono['scale'] as String).replaceAll('x', ''));
        final lado = (puntos * escala).round();
        final imagen = await _pintar(svg, lado, redondeado: false);
        final rgba = await imagen.toByteData();
        File('$_ios/${icono['filename']}')
            .writeAsBytesSync(_pngSinAlfa(rgba!.buffer.asUint8List(), lado));
        imagen.dispose();
      }

      svg.picture.dispose();
    });
  });
}

Future<ui.Image> _pintar(PictureInfo svg, int lado,
    {required bool redondeado}) async {
  final grabadora = ui.PictureRecorder();
  final lienzo = ui.Canvas(grabadora);
  final pintura = ui.Paint()..color = _fondo;
  final total = lado.toDouble();

  if (redondeado) {
    final margen = total / 24;
    lienzo.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(
            margen, margen, total - 2 * margen, total - 2 * margen),
        ui.Radius.circular(total * 0.2),
      ),
      pintura,
    );
  } else {
    lienzo.drawRect(ui.Rect.fromLTWH(0, 0, total, total), pintura);
  }

  final diametro = total * _escalaSimbolo;
  lienzo.translate((total - diametro) / 2, (total - diametro) / 2);
  lienzo.scale(diametro / svg.size.width);
  lienzo.drawPicture(svg.picture);

  final dibujo = grabadora.endRecording();
  final imagen = await dibujo.toImage(lado, lado);
  dibujo.dispose();
  return imagen;
}

/// PNG RGB de 8 bits. dart:ui siempre exporta con canal alfa, así que para iOS
/// se codifica a mano.
Uint8List _pngSinAlfa(Uint8List rgba, int lado) {
  final filas = BytesBuilder();
  for (var y = 0; y < lado; y++) {
    filas.addByte(0); // sin filtro
    for (var x = 0; x < lado; x++) {
      final i = (y * lado + x) * 4;
      filas.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }

  final cabecera = ByteData(13)
    ..setUint32(0, lado)
    ..setUint32(4, lado)
    ..setUint8(8, 8) // bits por canal
    ..setUint8(9, 2); // color RGB

  final png = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void bloque(String tipo, List<int> datos) {
    final cuerpo = [...ascii.encode(tipo), ...datos];
    png
      ..add(_uint32(datos.length))
      ..add(cuerpo)
      ..add(_uint32(_crc32(cuerpo)));
  }

  bloque('IHDR', cabecera.buffer.asUint8List());
  bloque('IDAT', zlib.encode(filas.takeBytes()));
  bloque('IEND', const []);
  return png.takeBytes();
}

Uint8List _uint32(int valor) =>
    (ByteData(4)..setUint32(0, valor)).buffer.asUint8List();

int _crc32(List<int> datos) {
  var crc = 0xFFFFFFFF;
  for (final byte in datos) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
