import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/proveedores.dart';
import '../../datos/selector_de_archivos.dart';

/// Tope del contrato para el logo (CON-010).
const maximoDelLogo = 500 * 1024;

const _tiposDelLogo = {'image/png', 'image/jpeg'};

/// Tipo MIME del logo, con la extensión como respaldo cuando el navegador no
/// lo informa. `null` si no es PNG ni JPG.
String? tipoDelLogo(ArchivoElegido archivo) {
  final tipo = archivo.tipo.toLowerCase();
  if (_tiposDelLogo.contains(tipo)) return tipo;
  if (tipo.isNotEmpty) return null;
  final nombre = archivo.nombre.toLowerCase();
  if (nombre.endsWith('.png')) return 'image/png';
  if (nombre.endsWith('.jpg') || nombre.endsWith('.jpeg')) return 'image/jpeg';
  return null;
}

/// Logo de la clínica en sus documentos (CON-010): verlo, subirlo,
/// reemplazarlo y quitarlo. El backend vuelve a validar tipo y tamaño.
class SeccionDeLogo extends ConsumerStatefulWidget {
  const SeccionDeLogo({super.key});

  @override
  ConsumerState<SeccionDeLogo> createState() => _EstadoDelLogo();
}

class _EstadoDelLogo extends ConsumerState<SeccionDeLogo> {
  bool _ocupado = false;
  String? _error;

  Future<void> _subir() async {
    final ArchivoElegido? archivo;
    try {
      archivo = await ref
          .read(selectorDeArchivosProvider)
          .elegir(acepta: 'image/png,image/jpeg');
    } on Object {
      setState(() => _error = 'No se pudo leer el archivo.');
      return;
    }
    if (archivo == null || !mounted) return;
    final tipo = tipoDelLogo(archivo);
    if (tipo == null) {
      setState(() => _error = 'El logo debe ser PNG o JPG.');
      return;
    }
    final bytes = archivo.bytes;
    if (bytes.length > maximoDelLogo) {
      setState(() => _error = 'El logo debe pesar como máximo 500 KB.');
      return;
    }
    await _hacer(
      () => ref
          .read(repositorioDeConfiguracionProvider)
          .subirLogo(bytes, tipo: tipo),
      'Logo actualizado',
    );
  }

  Future<void> _quitar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Quitar el logo?'),
        content: const Text(
          'Los documentos nuevos saldrán sin logo hasta que subas otro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    await _hacer(
      () => ref.read(repositorioDeConfiguracionProvider).quitarLogo(),
      'Logo quitado',
    );
  }

  Future<void> _hacer(Future<void> Function() accion, String aviso) async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await accion();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _error = mensajeDeError(error);
      });
      return;
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    ref.invalidate(logoDeClinicaProvider);
    mensajero.showSnackBar(SnackBar(content: Text(aviso)));
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(logoDeClinicaProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(logoDeClinicaProvider),
        ),
        data: (logo) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('PNG o JPG de hasta 500 KB. Sale en la receta en PDF.'),
            const SizedBox(height: VetcatEspaciado.s),
            if (logo == null)
              const Text('La clínica no tiene logo.')
            else
              Image.memory(
                logo,
                height: 96,
                semanticLabel: 'Logo de la clínica',
                errorBuilder: (_, _, _) =>
                    const Text('No se pudo mostrar el logo.'),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: VetcatEspaciado.s),
            Wrap(
              spacing: VetcatEspaciado.s,
              runSpacing: VetcatEspaciado.s,
              children: [
                FilledButton.icon(
                  onPressed: _ocupado ? null : _subir,
                  icon: const Icon(Icons.upload_outlined),
                  label: Text(logo == null ? 'Subir logo' : 'Reemplazar logo'),
                ),
                if (logo != null)
                  OutlinedButton.icon(
                    onPressed: _ocupado ? null : _quitar,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Quitar logo'),
                  ),
              ],
            ),
          ],
        ),
      );
}
