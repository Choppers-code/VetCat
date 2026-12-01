import 'package:flutter/material.dart';

/// Lo común a todas las pantallas de la vista.
class MarcoDeCliente extends StatelessWidget {
  const MarcoDeCliente({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) => hijo;
}

/// Relleno hasta que exista el portal del cliente.
class InicioDeCliente extends StatelessWidget {
  const InicioDeCliente({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('Vista de cliente'));
}
