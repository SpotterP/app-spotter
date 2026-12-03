import 'package:flutter/material.dart';

// Colores de Spotter. Son los mismos que usa la web (las variables de webapp-spotter/src/styles/index.css),
// para que la app y la web se vean como la misma marca: amarillo Spotter y negro cálido.
class AppColors {
  // El amarillo de Spotter: botones principales y elementos destacados. Encima va texto oscuro
  static const spot = Color(0xFFFFD012);
  static const spotPressed = Color(0xFFE6B800);
  static const onSpot = Color(0xFF12110D);

  // Tema oscuro (el de la web por defecto)
  static const darkBg = Color(0xFF0E0E0C);
  static const darkSurface = Color(0xFF191917);
  static const darkSurfaceRaised = Color(0xFF252522);
  static const darkBorder = Color(0xFF33332F);
  static const darkBorderStrong = Color(0xFF7B7B72);
  static const darkInk = Color(0xFFF5F3EA);
  static const darkInkMuted = Color(0xFFA9A79C);
  static const darkSpotText = Color(0xFFFFD012);
  static const darkSpotTint = Color(0xFF2B2607);
  static const darkSuccess = Color(0xFF3AD6B4);
  static const darkDanger = Color(0xFFFF7366);
  static const darkOnDanger = Color(0xFF12110D);

  // Tema claro. El texto amarillo no se leería sobre blanco, así que el texto destacado
  // (enlaces, la línea de la gráfica) usa un dorado oscuro, igual que en la web
  static const lightBg = Color(0xFFFFFFFF);
  static const lightSurface = Color(0xFFF6F6F6);
  static const lightSurfaceRaised = Color(0xFFECECEC);
  static const lightBorder = Color(0xFFDCDCDC);
  static const lightBorderStrong = Color(0xFF767676);
  static const lightInk = Color(0xFF12110D);
  static const lightInkMuted = Color(0xFF5A584E);
  static const lightSpotText = Color(0xFF725500);
  static const lightSpotTint = Color(0xFFFFF3B5);
  static const lightSuccess = Color(0xFF006B58);
  static const lightDanger = Color(0xFFB92718);
  static const lightOnDanger = Color(0xFFFFFFFF);

  // La figura del cuerpo (mapa muscular de Progreso). Los músculos sin entrenar van en gris y los
  // entrenados en 4 tonos del amarillo de Spotter, del más suave al más fuerte
  static const lightFigureBody = Color(0xFFDDDCD6);
  static const lightFigureSkin = Color(0xFFCBCAC3);
  static const lightFigureSilhouette = Color(0xFFB9B8B1);
  static const lightFigureEdge = Color(0xFF9E9D95);
  static const lightFigureIntensity = [Color(0xFFFFEEA0), Color(0xFFFFD84A), Color(0xFFF5B300), Color(0xFFD98600)];

  static const darkFigureBody = Color(0xFF3A3A35);
  static const darkFigureSkin = Color(0xFF2C2C28);
  static const darkFigureSilhouette = Color(0xFF0B0B0A);
  static const darkFigureEdge = Color(0xFF4A4A44);
  static const darkFigureIntensity = [Color(0xFF5C4C09), Color(0xFF9B7C06), Color(0xFFDCB00C), Color(0xFFFFD84A)];

  // La figura en modo recuperación: rojo (cargado), naranja (casi recuperado) y verde (recuperado).
  // Bien distintos entre sí y del gris de lo que no tiene datos, en los dos temas
  static const lightFigureRecovery = [Color(0xFFD7372B), Color(0xFFF08A1C), Color(0xFF23A26B)];
  static const darkFigureRecovery = [Color(0xFFFF5A4E), Color(0xFFFFA23A), Color(0xFF34CB86)];
}
