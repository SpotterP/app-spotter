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
}
