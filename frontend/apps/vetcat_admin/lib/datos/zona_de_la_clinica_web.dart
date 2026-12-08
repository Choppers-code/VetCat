import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('Intl.DateTimeFormat')
extension type _FormatoDeFecha._(JSObject _) implements JSObject {
  external factory _FormatoDeFecha(String locales, JSObject opciones);
  external JSArray<_ParteDeFecha> formatToParts(JSAny fecha);
}

extension type _ParteDeFecha._(JSObject _) implements JSObject {
  external String get type;
  external String get value;
}

/// Desfase de la zona IANA para un momento, calculado por el navegador.
Duration desfaseDeZona(String zona, DateTime momento) {
  try {
    final opciones = JSObject()
      ..['timeZone'] = zona.toJS
      ..['hour12'] = false.toJS
      ..['year'] = 'numeric'.toJS
      ..['month'] = '2-digit'.toJS
      ..['day'] = '2-digit'.toJS
      ..['hour'] = '2-digit'.toJS
      ..['minute'] = '2-digit'.toJS
      ..['second'] = '2-digit'.toJS;
    final formato = _FormatoDeFecha('en-US', opciones);
    final partes = formato
        .formatToParts(momento.millisecondsSinceEpoch.toJS)
        .toDart;
    int valor(String tipo) =>
        int.parse(partes.firstWhere((parte) => parte.type == tipo).value);
    final pared = DateTime.utc(
      valor('year'),
      valor('month'),
      valor('day'),
      valor('hour') % 24,
      valor('minute'),
      valor('second'),
    );
    return pared.difference(momento.toUtc());
  } on Object {
    return momento.toLocal().timeZoneOffset;
  }
}
