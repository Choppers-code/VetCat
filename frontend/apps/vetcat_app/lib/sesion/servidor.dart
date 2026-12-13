import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Computadora donde corre VetCat en la red local. La demo entrega el sistema
/// en una imagen de Docker y su dirección cambia con cada red wifi, así que no
/// puede quedar fija al compilar.
class Servidor {
  const Servidor(this.host);

  final String host;

  /// Acepta lo que la persona suele pegar (`http://192.168.1.20:8090/`) y se
  /// queda solo con la computadora. `null` si no es una dirección válida.
  static Servidor? desdeTexto(String texto) {
    var limpio = texto.trim().toLowerCase();
    if (limpio.isEmpty) return null;
    if (!limpio.contains('://')) limpio = 'http://$limpio';
    final host = Uri.tryParse(limpio)?.host ?? '';
    return RegExp(r'^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$').hasMatch(host)
        ? Servidor(host)
        : null;
  }

  /// Los puertos son los que publica la imagen de entrega.
  String get urlApi => 'http://$host:8090/api/v1';
  String get emisor => 'http://$host:8080/realms/vetcat';
}

/// Dónde se recuerda la dirección escrita. No es secreta; se usa el mismo
/// almacenamiento que ya trae la app para no sumar otra librería.
abstract interface class AlmacenDeServidor {
  Future<String?> leer();
  Future<void> guardar(String host);
}

class AlmacenDeServidorSeguro implements AlmacenDeServidor {
  AlmacenDeServidorSeguro([FlutterSecureStorage? almacen])
    : _almacen = almacen ?? const FlutterSecureStorage();

  static const _clave = 'vetcat.servidor';

  final FlutterSecureStorage _almacen;

  @override
  Future<String?> leer() => _almacen.read(key: _clave);

  @override
  Future<void> guardar(String host) => _almacen.write(key: _clave, value: host);
}

final almacenDeServidorProvider = Provider<AlmacenDeServidor>(
  (ref) => AlmacenDeServidorSeguro(),
);

/// Lo guardado en el teléfono, leído antes de arrancar la app.
final servidorInicialProvider = Provider<Servidor?>((ref) => null);

/// `null` mientras nadie escriba otra: se usan las direcciones de compilación.
final servidorProvider = NotifierProvider<ControladorDeServidor, Servidor?>(
  ControladorDeServidor.new,
);

class ControladorDeServidor extends Notifier<Servidor?> {
  @override
  Servidor? build() => ref.watch(servidorInicialProvider);

  Future<void> cambiar(Servidor servidor) async {
    await ref.read(almacenDeServidorProvider).guardar(servidor.host);
    state = servidor;
  }
}
