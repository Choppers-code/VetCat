/// Tokens de diseño de VetCat: el único lugar donde viven los colores, la
/// tipografía, los espaciados y los radios. Cambiar el aspecto de la app es
/// cambiar este archivo; el resto del código solo los referencia.
///
/// Paleta del área 4 (turquesa con acento coral, issue #60), ampliada para el
/// rediseño minimalista (#263).
library;

import 'package:flutter/painting.dart';

/// Colores de la marca y de los estados.
abstract final class VetcatColores {
  /// Turquesa de la marca. Contraste 4,9:1 con texto blanco.
  static const Color principal = Color(0xFF0E7C86);

  /// Coral de acento. Con texto blanco no llega a 4,5:1: usar [sobreAcento].
  static const Color acento = Color(0xFFF28C6B);

  static const Color fondo = Color(0xFFF7FAFA);
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color texto = Color(0xFF1E2A2B);
  static const Color borde = Color(0xFFD3E0E1);

  /// Texto de apoyo: subtítulos y ayudas.
  static const Color textoSecundario = Color(0xFF536668);

  /// Turquesa para degradados y para texto sobre [suave].
  static const Color principalOscuro = Color(0xFF0A5F67);

  /// Fondo turquesa tenue de iconos y selecciones.
  static const Color suave = Color(0xFFE3F2F3);

  /// Fondo coral tenue de avisos amables.
  static const Color durazno = Color(0xFFFDE6DD);

  /// Sombra de las tarjetas.
  static const Color sombra = Color(0x2414464B);

  static const Color exito = Color(0xFF2E7D32);
  static const Color aviso = Color(0xFF9A5B00);
  static const Color error = Color(0xFFC62828);

  /// Color del texto sobre [principal].
  static const Color sobrePrincipal = Color(0xFFFFFFFF);

  /// Color del texto sobre [acento].
  static const Color sobreAcento = texto;

  /// Color del texto sobre [exito], [aviso] y [error].
  static const Color sobreEstado = Color(0xFFFFFFFF);
}

/// Colores de la agenda (#196). Se usan para marcar a cada veterinario: nunca
/// como único dato, siempre junto a su nombre.
abstract final class VetcatAgenda {
  static const List<Color> veterinarios = [
    Color(0xFF0E7C86),
    Color(0xFFD9573A),
    Color(0xFF3F6FD1),
    Color(0xFF8E5BC4),
    Color(0xFF4C9A2A),
    Color(0xFFB88A00),
  ];
}

/// Escala tipográfica (tamaños en puntos lógicos). La fuente es la del
/// sistema; no se añade ninguna dependencia de fuentes.
abstract final class VetcatTipografia {
  static const double marca = 38;
  static const double titulo = 28;
  static const double subtitulo = 20;
  static const double cuerpo = 16;
  static const double cuerpoPequeno = 14;
  static const double etiqueta = 12;

  static const FontWeight pesoNormal = FontWeight.w400;
  static const FontWeight pesoEnfasis = FontWeight.w600;
}

/// Espaciados y tamaños de contacto.
abstract final class VetcatEspaciado {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;

  /// Tamaño mínimo de un objetivo táctil.
  static const double objetivoTactil = 48;
}

/// Radios de esquina.
abstract final class VetcatRadios {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;

  /// Tarjetas.
  static const double xl = 20;

  /// Botones y campos: extremos completamente redondos.
  static const double pildora = 28;
}

/// Elevaciones.
abstract final class VetcatElevacion {
  static const double tarjeta = 3;
}

/// Colores de las ilustraciones propias (#263). Solo para dibujos: no se usan
/// en texto ni en controles.
abstract final class VetcatIlustracion {
  static const Color tinta = Color(0xFF2B2320);
  static const Color brillo = Color(0xFFFFFFFF);

  static const Color perroCuerpo = Color(0xFFE0A55C);
  static const Color perroCabeza = Color(0xFFE9B26A);
  static const Color perroOreja = Color(0xFFC98741);
  static const Color perroClaro = Color(0xFFF8DFB6);
  static const Color perroLengua = Color(0xFFF2737A);

  static const Color gatoCuerpo = Color(0xFF9AA3A8);
  static const Color gatoCabeza = Color(0xFFA3ACB1);
  static const Color gatoOreja = Color(0xFF8D969B);
  static const Color gatoRaya = Color(0xFF6C757A);
  static const Color gatoClaro = Color(0xFFF4F5F5);
  static const Color gatoRosa = Color(0xFFF6B7A8);
  static const Color gatoOjo = Color(0xFFA8C94A);
  static const Color gatoNariz = Color(0xFFE7877E);
  static const Color gatoBoca = Color(0xFF4A5255);
}
