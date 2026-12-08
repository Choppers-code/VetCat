import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/repositorio_del_portal.dart';
import '../../sesion/controlador_de_sesion.dart';

const funcionPortal = 'portal_cliente';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _cuando(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year} '
    '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

/// Si la sesión puede invitar al portal: el plan incluye `portal_cliente` y
/// la persona administra o atiende la recepción, como exige el backend.
bool puedeInvitarAlPortal(EstadoDeSesion estado) =>
    estado is ConSesion &&
    estado.funciones.contains(funcionPortal) &&
    (estado.esAdminDeClinica || estado.esRecepcionistaDeClinica);

/// 503 es el correo caído: se ofrece el código manual. Lo demás, como
/// siempre (409 y 422 con el texto del backend).
String _mensajeDeInvitacion(Object error) =>
    error is ErrorDeApi && error.codigoHttp == 503
    ? 'El envío de correo no está disponible ahora. Genera un código y '
          'entrégaselo en persona.'
    : mensajeDeError(error);

/// Invitación al portal desde la ficha (IDA-007) y código manual (IDA-008).
/// Los dos dejan sin efecto el código pendiente anterior.
class PortalDelCliente extends ConsumerWidget {
  const PortalDelCliente({required this.propietario, super.key});

  final PropietarioResponse propietario;

  Future<bool> _confirmar(
    BuildContext context, {
    required String titulo,
    required String texto,
    required String accion,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (contexto) => AlertDialog(
          title: Text(titulo),
          content: SizedBox(width: 460, child: Text(texto)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contexto).pop(false),
              child: const Text('Volver'),
            ),
            SizedBox(
              width: 150,
              child: FilledButton(
                onPressed: () => Navigator.of(contexto).pop(true),
                child: Text(accion),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _invitar(BuildContext context, WidgetRef ref) async {
    final correo = propietario.correo!;
    final avisos = ScaffoldMessenger.of(context);
    final seguir = await _confirmar(
      context,
      titulo: 'Invitar al portal',
      texto:
          'Se enviará a $correo un código para crear su cuenta en la app. '
          'Si tenía un código pendiente, deja de servir.',
      accion: 'Enviar',
    );
    if (!seguir) return;
    try {
      final expira = await ref
          .read(repositorioDelPortalProvider)
          .invitar(propietario.id);
      avisos.showSnackBar(
        SnackBar(
          content: Text(
            'Invitación enviada a $correo. El código caduca el '
            '${_cuando(expira)}.',
          ),
        ),
      );
    } on Object catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(_mensajeDeInvitacion(e))));
    }
  }

  Future<void> _generarCodigo(BuildContext context, WidgetRef ref) async {
    final avisos = ScaffoldMessenger.of(context);
    final seguir = await _confirmar(
      context,
      titulo: 'Generar código',
      texto:
          'El código se muestra una sola vez para entregarlo en persona. Si '
          'tenía un código pendiente, deja de servir.',
      accion: 'Generar',
    );
    if (!seguir || !context.mounted) return;
    final CodigoDeVinculacion codigo;
    try {
      codigo = await ref
          .read(repositorioDelPortalProvider)
          .generarCodigo(propietario.id);
    } on Object catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (contexto) => AlertDialog(
        title: Text('Código de ${propietario.nombre}'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: VetcatEspaciado.s,
            children: [
              SelectableText(
                codigo.codigo,
                style: Theme.of(contexto).textTheme.headlineMedium,
              ),
              Text('Caduca el ${_cuando(codigo.expiraEn)}. Es de un solo uso.'),
              const Text(
                'Se muestra solo esta vez: anótalo o díctalo ahora. En la '
                'app, el cliente crea su cuenta y escribe este código.',
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: 120,
            child: FilledButton(
              onPressed: () => Navigator.of(contexto).pop(),
              child: const Text('Listo'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conCorreo = propietario.correo?.trim().isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        Text(
          'Portal del cliente',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Row(
          spacing: VetcatEspaciado.m,
          children: [
            SizedBox(
              width: 200,
              child: FilledButton.icon(
                onPressed: conCorreo ? () => _invitar(context, ref) : null,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Invitar al portal'),
              ),
            ),
            SizedBox(
              width: 190,
              child: OutlinedButton.icon(
                onPressed: () => _generarCodigo(context, ref),
                icon: const Icon(Icons.key_outlined),
                label: const Text('Generar código'),
              ),
            ),
          ],
        ),
        if (!conCorreo)
          const Text(
            'Sin correo no se puede invitar: regístralo en «Editar datos» o '
            'genera un código.',
          ),
      ],
    );
  }
}
