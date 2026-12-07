import 'package:flutter/material.dart';

/// Mientras se restaura la sesión o vuelve el redirect de Keycloak.
class PantallaDeEspera extends StatelessWidget {
  const PantallaDeEspera({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
