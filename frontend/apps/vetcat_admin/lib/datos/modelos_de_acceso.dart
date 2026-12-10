/// Tokens que devolvió la API al iniciar o renovar la sesión (ADR-0013).
///
/// Viven solo en memoria: el objeto se guarda en la credencial de la sesión y
/// no se escribe en ningún almacén.
class TokensDeAcceso {
  TokensDeAcceso({
    required this.acceso,
    required this.refresco,
    this.idToken,
    required int segundosDeVida,
    DateTime? ahora,
  }) : vence = (ahora ?? DateTime.now()).add(Duration(seconds: segundosDeVida));

  /// Lee la respuesta de la API; un cuerpo incompleto es un error de formato.
  factory TokensDeAcceso.fromJson(
    Map<String, Object?> json, {
    DateTime? ahora,
  }) {
    final acceso = json['acceso'];
    final refresco = json['refresco'];
    if (acceso is! String || refresco is! String) {
      throw const FormatException('La respuesta de sesión está incompleta');
    }
    return TokensDeAcceso(
      acceso: acceso,
      refresco: refresco,
      idToken: json['idToken'] as String?,
      segundosDeVida: (json['segundosDeVida'] as num?)?.toInt() ?? 0,
      ahora: ahora,
    );
  }

  final String acceso;
  final String refresco;
  final String? idToken;
  final DateTime vence;
}
