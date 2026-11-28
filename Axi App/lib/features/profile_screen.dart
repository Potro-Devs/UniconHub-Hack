import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../ui/shared.dart';
import 'file_exchange.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.store});
  final AxiStore store;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? message;
  bool busy = false;
  Uint8List? apk;
  Future<void> _task(Future<void> Function() fn) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) setState(() => message = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _prepareApk({bool share = false}) async {
    try {
      apk ??= (await rootBundle.load('assets/distribution/axi-alumno.apk'))
          .buffer
          .asUint8List();
    } on FlutterError {
      throw const FormatException(
        'El APK alumno se incluye en la compilación Android docente. En la vista web utiliza el APK generado en la carpeta dist.',
      );
    }
    final checksum = sha256.convert(apk!).toString();
    if (share) {
      await FileExchange.shareBytes(
        apk!,
        '$appName-Alumno-1.0.0.apk',
        'application/vnd.android.package-archive',
      );
    } else {
      await FileExchange.saveBytes(
        apk!,
        '$appName-Alumno-1.0.0.apk',
        'application/vnd.android.package-archive',
      );
    }
    if (mounted) {
      setState(
        () => message =
            'Versión alumno 1.0.0 · ${(apk!.length / 1024 / 1024).toStringAsFixed(1)} MB\nLista para compartir sin internet.\nSHA-256: $checksum',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Perfil docente')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        AxiCard(
          child: Row(
            children: [
              const AvatarBadge('LM'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AxiTitle(widget.store.teacherName, size: 24),
                    Text('Docente · ${widget.store.groupCode}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AxiCard(
          color: AxiColors.lilac,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.phonelink_ring_outlined,
                size: 38,
                color: AxiColors.primary,
              ),
              const SizedBox(height: 10),
              const AxiTitle('Axi para tus alumnos', size: 27),
              const Text(
                'La versión alumno tiene su propio APK y no incluye acceso docente. En esta edición Android ya va incluida: compártela por Bluetooth, Quick Share o USB, aunque no haya internet.',
              ),
              const SizedBox(height: 16),
              AxiButton(
                'Descargar versión alumno',
                icon: Icons.download_outlined,
                onPressed: busy ? null : () => _task(() => _prepareApk()),
              ),
              const SizedBox(height: 8),
              AxiButton(
                'Compartir APK sin internet',
                secondary: true,
                icon: Icons.share_outlined,
                onPressed: busy
                    ? null
                    : () => _task(() => _prepareApk(share: true)),
              ),
              const SizedBox(height: 10),
              const Text(
                'Android pedirá autorización para instalar aplicaciones desde esa fuente. Comparte únicamente el APK firmado de tu escuela; no se necesitan claves de Gemini.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AxiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AxiTitle('También viajan las actividades', size: 24),
              const Text(
                'Compartir el APK instala la app. Para llevar tareas de tu grupo, comparte además su paquete de actividades. Los alumnos pueden devolverte un archivo de respuestas.',
              ),
              const SizedBox(height: 12),
              AxiButton(
                'Compartir actividades del grupo',
                secondary: true,
                icon: Icons.folder_zip_outlined,
                onPressed: busy
                    ? null
                    : () => _task(widget.store.exportLearningPack),
              ),
              const SizedBox(height: 8),
              AxiButton(
                'Recibir respuestas de un alumno',
                secondary: true,
                icon: Icons.file_open_outlined,
                onPressed: busy
                    ? null
                    : () => _task(widget.store.importStudentResponses),
              ),
              if (AxiStore.maps(widget.store.data['importedResponses'])
                  .isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Archivos recibidos localmente. Revisa la identidad y cada respuesta antes de registrarlas en la escuela.',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AxiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AxiTitle('Conexión con la escuela', size: 24),
              Text(widget.store.apiBase, style: const TextStyle(fontSize: 12)),
              TextButton.icon(
                onPressed: _server,
                icon: const Icon(Icons.settings_ethernet),
                label: const Text('Configurar servidor local o internet'),
              ),
              AxiButton(
                'Sincronizar cambios guardados',
                onPressed: busy
                    ? null
                    : () => _task(() async {
                        await widget.store.sync();
                        if (mounted) {
                          setState(
                            () => message = widget.store.isDemo
                                ? 'Modo demostración: los datos se guardan solo en este dispositivo.'
                                : 'Pendientes: ${widget.store.pendingCount}. Los conflictos permanecen para revisión.',
                          );
                        }
                      }),
              ),
            ],
          ),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(12),
            child: LinearProgressIndicator(),
          ),
        for (final op in widget.store.outbox.where((o) => o['error'] != null))
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: AxiCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Un envío necesita revisión',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('${op['error']}'),
                  const Text(
                    'La copia local se conserva. No se sustituirá un registro ya guardado en la escuela.',
                    style: TextStyle(fontSize: 12),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => _task(() async {
                                await widget.store.resolveOperation(
                                  '${op['id']}',
                                  retry: true,
                                );
                                await widget.store.sync();
                              }),
                        child: const Text('Volver a intentar'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final keepLocal = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text(
                                      'Conservar solo la copia local',
                                    ),
                                    content: const Text(
                                      'Este envío dejará de reintentarse. Las respuestas seguirán en este teléfono y el registro de la escuela permanecerá intacto.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Conservar local'),
                                      ),
                                    ],
                                  ),
                                );
                                if (keepLocal == true) {
                                  await _task(
                                    () => widget.store.resolveOperation(
                                      '${op['id']}',
                                      retry: false,
                                    ),
                                  );
                                }
                              },
                        child: const Text('Conservar solo en teléfono'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        for (final received in AxiStore.maps(
          widget.store.data['importedResponses'],
        ))
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: AxiCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Respuestas recibidas · revisión docente',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${widget.store.students.where((s) => s['id'] == received['resolvedStudentId']).firstOrNull?['name'] ?? received['studentAlias'] ?? 'Tarjeta sin identificar'}',
                  ),
                  if (received['resolvedStudentId'] == null)
                    const Text(
                      'Confirma a quién corresponde este archivo antes de usarlo.',
                    ),
                  for (final answer
                      in (received['answers'] as Map).values.whereType<Map>())
                    Text(
                      'Actividad ${answer['assignmentId']} · reactivo ${answer['position']}: ${answer['optionLabel'] ?? 'Sin responder'}${(answer['hintLevel'] as num? ?? 0) > 0 ? ' · con apoyo' : ''}',
                    ),
                  const Text(
                    'Este archivo no modifica automáticamente el historial oficial.',
                    style: TextStyle(fontSize: 12, color: AxiColors.muted),
                  ),
                ],
              ),
            ),
          ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.all(14),
            child: SelectableText(message!),
          ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () async {
            await widget.store.logout();
            if (context.mounted) Navigator.pop(context);
          },
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
  Future<void> _server() async {
    final controller = TextEditingController(text: widget.store.apiBase);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Servidor de la escuela'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Usa el servidor HTTPS de la escuela. Para el piloto sin HTTPS, el APK debe compilarse con la IP privada exacta del servidor; cambiarla requiere compilarlo de nuevo. No escribas aquí ninguna clave de Gemini. Al cambiar de servidor se cerrará la sesión actual.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                hintText: 'https://escuela.example/api/v1',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final uri = Uri.tryParse(controller.text.trim());
              if (uri == null ||
                  !['http', 'https'].contains(uri.scheme) ||
                  uri.host.isEmpty) {
                return;
              }
              await widget.store.setValue(
                'apiBase',
                controller.text.trim().replaceAll(RegExp(r'/$'), ''),
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
  }
}
