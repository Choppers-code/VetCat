import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_configuracion.dart';

/// Logo de la clínica (CON-010): PNG o JPG de hasta 500 KB, se reemplaza o se
/// quita. El backend valida el tipo y el tamaño otra vez.
class SeccionLogo extends ConsumerWidget {
  const SeccionLogo({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.all(VetcatEspaciado.l),
    child: ref
        .watch(logoDeClinicaProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(logoDeClinicaProvider),
          ),
          data: (logo) => _ContenidoDelLogo(logo),
        ),
  );
}

class _ContenidoDelLogo extends ConsumerStatefulWidget {
  const _ContenidoDelLogo(this.logo);

  final LogoDeClinica? logo;

  @override
  ConsumerState<_ContenidoDelLogo> createState() => _EstadoDelLogo();
}

class _EstadoDelLogo extends ConsumerState<_ContenidoDelLogo> {
  static const _maximo = 512000;
  bool _ocupado = false;
  String? _error;

  Future<void> _subir() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    try {
      final imagen = await ref.read(selectorDeImagenProvider).elegir();
      if (imagen == null) return;
      final tipo = imagen.tipo.isEmpty
          ? tipoDeImagen(imagen.bytes)
          : imagen.tipo;
      if (tipo != 'image/png' && tipo != 'image/jpeg') {
        throw const _LogoInvalido('El logo debe ser PNG o JPG.');
      }
      if (imagen.bytes.length > _maximo) {
        throw const _LogoInvalido('El logo no puede pasar de 500 KB.');
      }
      await ref
          .read(repositorioDeConfiguracionProvider)
          .subirLogo(imagen.bytes, tipo);
      ref.invalidate(logoDeClinicaProvider);
      mensajero.showSnackBar(const SnackBar(content: Text('Logo guardado')));
    } on _LogoInvalido catch (error) {
      if (mounted) setState(() => _error = error.mensaje);
    } on Object catch (error) {
      if (mounted) setState(() => _error = mensajeDeError(error));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _quitar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar el logo?'),
        content: const Text(
          'Los documentos de la clínica quedarán solo con su nombre, '
          'dirección y teléfono.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await ref.read(repositorioDeConfiguracionProvider).quitarLogo();
      ref.invalidate(logoDeClinicaProvider);
      mensajero.showSnackBar(const SnackBar(content: Text('Logo quitado')));
    } on Object catch (error) {
      if (mounted) setState(() => _error = mensajeDeError(error));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    final logo = widget.logo;
    return ListView(
      children: [
        Text('Logo de la clínica', style: tema.headlineMedium),
        const SizedBox(height: VetcatEspaciado.s),
        Text(
          'Se usa en los PDF de citas y recetas y en los tickets. '
          'Acepta PNG o JPG de hasta 500 KB.',
          style: tema.bodyMedium,
        ),
        const SizedBox(height: VetcatEspaciado.m),
        if (logo == null)
          const Text(
            'Tu clínica no tiene logo: los documentos llevan solo el nombre, '
            'la dirección y el teléfono.',
          )
        else
          Image.memory(
            Uint8List.fromList(logo.bytes),
            height: 120,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Text('No se pudo mostrar el logo.'),
          ),
        if (_error != null) ...[
          const SizedBox(height: VetcatEspaciado.s),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: VetcatEspaciado.m),
        Wrap(
          spacing: VetcatEspaciado.s,
          runSpacing: VetcatEspaciado.s,
          children: [
            SizedBox(
              width: 200,
              child: FilledButton(
                onPressed: _ocupado ? null : _subir,
                child: Text(
                  _ocupado
                      ? 'Guardando…'
                      : logo == null
                      ? 'Subir logo'
                      : 'Reemplazar logo',
                ),
              ),
            ),
            if (logo != null)
              SizedBox(
                width: 200,
                child: OutlinedButton(
                  onPressed: _ocupado ? null : _quitar,
                  child: const Text('Quitar logo'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LogoInvalido implements Exception {
  const _LogoInvalido(this.mensaje);

  final String mensaje;
}
