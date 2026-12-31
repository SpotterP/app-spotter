import 'package:flutter/material.dart';

// Colores de Spotter. Son los mismos que usa la web (las variables de webapp-spotter/src/styles/index.css),
// para que la app y la web se vean como la misma marca: amarillo Spotter y negro cálido.
class AppColors {
  // El amarillo de Spotter: botones principales y elementos destacados. Encima va texto oscuro
  static const spot = Color(0xFFFFD012);
  static const spotPressed = Color(0xFFE6B800);
  static const onSpot = Color(0xFF12110D);

  // Tema oscuro (el de la web por defecto). Paleta "Cromo": neutros fríos, no cálidos
  static const darkBg = Color(0xFF0A0A0C);
  static const darkSurface = Color(0xFF15161A);
  static const darkSurfaceRaised = Color(0xFF1F2026);
  static const darkBorder = Color(0xFF2A2C31);
  static const darkBorderStrong = Color(0xFF6E7480);
  static const darkInk = Color(0xFFF2F4F6);
  static const darkInkMuted = Color(0xFF9AA0A8);
  static const darkSpotText = Color(0xFFFFD012);
  static const darkSpotTint = Color(0xFF2B2607);
  static const darkSuccess = Color(0xFF3AD6B4);
  static const darkDanger = Color(0xFFFF7366);
  static const darkOnDanger = Color(0xFF12110D);

  // Tema claro. El texto amarillo no se leería sobre blanco, así que el texto destacado
  // (enlaces, la línea de la gráfica) usa un dorado oscuro, igual que en la web
  static const lightBg = Color(0xFFEFF1F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceRaised = Color(0xFFF2F4F7);
  static const lightBorder = Color(0xFFE4E8ED);
  static const lightBorderStrong = Color(0xFF78808F);
  static const lightInk = Color(0xFF12151A);
  static const lightInkMuted = Color(0xFF5F6875);
  static const lightSpotText = Color(0xFF725500);
  static const lightSpotTint = Color(0xFFFFF3B5);
  static const lightSuccess = Color(0xFF006B58);
  static const lightDanger = Color(0xFFB92718);
  static const lightOnDanger = Color(0xFFFFFFFF);

  // Paleta "Cromo": las tarjetas son una chapa de metal oscuro con un degradado en diagonal y un
  // bisel de 1px (claro arriba, oscuro abajo) que les da el relieve. Los mismos valores en toda la app
  static const chromeTop = Color(0xFF2B2E34);
  static const chromeMid = Color(0xFF141519);
  static const chromeEnd = Color(0xFF1D1F24);
  static const chromeEdge = Color(0xFF3C3F46);
  // El bisel: blanco muy suave por el borde de arriba, negro por el de abajo
  static const chromeBevelLight = Color(0x2EFFFFFF);
  static const chromeBevelDark = Color(0x99000000);
  static const chromeShadow = Color(0x66000000);

  // Las mismas tarjetas en claro: blanco que baja a un gris azulado, con el borde fino
  static const chromeLightTop = Color(0xFFFFFFFF);
  static const chromeLightMid = Color(0xFFF8FAFC);
  static const chromeLightEnd = Color(0xFFF2F5F8);
  static const chromeLightEdge = Color(0xFFDDE3EA);
  static const chromeLightShadow = Color(0x14000000);

  // Las líneas finas que separan filas dentro de una tarjeta
  static const hairlineDark = Color(0xFF2A2C31);
  static const hairlineLight = Color(0xFFE4E8ED);

  // El fondo de pantalla: en oscuro un resplandor radial arriba a la izquierda sobre el negro, y en
  // claro un degradado vertical de blanco azulado a gris
  static const screenGlow = Color(0x14FFFFFF);
  static const screenLightTop = Color(0xFFF7F9FB);
  static const screenLightBottom = Color(0xFFE6EAEF);

  // El botón principal: amarillo con un degradado vertical que lo hace parecer metal pulido
  static const spotMetalTop = Color(0xFFFFE96B);
  static const spotMetalMid = Color(0xFFF3C400);
  static const spotMetalBottom = Color(0xFFFFD012);
  static const onSpotMetal = Color(0xFF17140A);
  // El secundario: chapa oscura con borde (en claro, blanca)
  static const chromeButtonTop = Color(0xFF2E3138);
  static const chromeButtonBottom = Color(0xFF1A1C21);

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
