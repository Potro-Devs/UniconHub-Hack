import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../ui/shared.dart';

/// Rebuild pixels from the cropped region: the original header and EXIF never
/// enter the persisted queue or the remote request.
Uint8List anonymousCrop(Map<String, dynamic> args) {
  final original = img.decodeImage(args['bytes'] as Uint8List);
  if (original == null) {
    throw const FormatException('La imagen no se pudo leer.');
  }
  final source = img.bakeOrientation(original);
  final r = (args['rect'] as List).cast<num>();
  var crop = img.copyCrop(
    source,
    x: (r[0] * source.width).round(),
    y: (r[1] * source.height).round(),
    width: (r[2] * source.width).round().clamp(1, source.width),
    height: (r[3] * source.height).round().clamp(1, source.height),
  );
  if (crop.width > 1800) crop = img.copyResize(crop, width: 1800);
  crop.exif = img.ExifData();
  return Uint8List.fromList(img.encodeJpg(crop, quality: 88));
}

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.store});
  final AxiStore store;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  Map<String, dynamic>? assignment, student;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    assignment = widget.store.assignments
        .where((a) => a['modality'] == 'paper')
        .firstOrNull;
    student = widget.store.students.firstOrNull;
    // Android may reclaim this activity while the camera is open.
    if (!kIsWeb) _recover();
  }

  Future<void> _recover() async {
    final lost = await ImagePicker().retrieveLostData();
    if (lost.files?.isNotEmpty == true) {
      final target = widget.store.data['scanDraftTarget'];
      if (target is Map) {
        final savedAssignment = widget.store.assignments
            .where((a) => a['id'] == target['assignmentId'])
            .firstOrNull;
        final savedStudent = widget.store.students
            .where((s) => s['id'] == target['studentId'])
            .firstOrNull;
        if (savedAssignment != null && savedStudent != null) {
          assignment = savedAssignment;
          student = savedStudent;
          await _prepare(lost.files!.first);
          return;
        }
      }
      if (mounted) {
        setState(
          () => error = 'La captura interrumpida no tenía destinatario confirmado. Selecciona nuevamente la hoja y el alumno antes de elegirla desde tus fotografías.',
        );
      }
    }
  }

  Future<void> _prepare(XFile file) async {
    if (!mounted || assignment == null || student == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final crop = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(builder: (_) => _CropScreen(bytes: bytes)),
    );
    if (crop == null) return;
    await widget.store.queueScan(
      crop: crop,
      assignmentId: assignment!['id'],
      studentId: student!['id'],
      questionCount: (assignment!['questionCount'] as num? ?? 4).toInt(),
    );
    if (mounted) setState(() {});
  }

  Future<void> _capture(ImageSource source) async {
    if (assignment == null || student == null) {
      setState(() => error = 'Selecciona la prueba y el alumno.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.cachePaperAssignment(assignment!);
      await widget.store.setValue('scanDraftTarget', {
        'assignmentId': assignment!['id'],
        'studentId': student!['id'],
      });
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 92,
        requestFullMetadata: false,
      );
      if (file != null) await _prepare(file);
      await widget.store.setValue('scanDraftTarget', null);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _read(Map<String, dynamic> scan) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.processScan('${scan['id']}');
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _review(Map<String, dynamic> scan) async {
    final count = (scan['questionCount'] as num).toInt();
    final proposed = AxiStore.maps(scan['answers']);
    final answers = List<String?>.generate(
      count,
      (i) =>
          proposed
                  .where((a) => a['position'] == i + 1)
                  .firstOrNull?['optionLabel']
              as String?,
    );
    var support = false;
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const AxiTitle('Revisa antes de guardar', size: 26),
                const Text(
                  'La lectura de Gemini es una propuesta. Verifica cada opción con la hoja. Una marca dudosa queda sin responder.',
                ),
                const SizedBox(height: 12),
                if (scan['imageBase64'] is String)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      base64Decode(scan['imageBase64']),
                      height: 180,
                      fit: BoxFit.contain,
                    ),
                  ),
                for (var i = 0; i < count; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reactivo ${i + 1}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final label in <String?>[
                              'A',
                              'B',
                              'C',
                              'D',
                              null,
                            ])
                              ChoiceChip(
                                label: Text(label ?? 'Sin responder'),
                                selected: answers[i] == label,
                                onSelected: (_) =>
                                    update(() => answers[i] = label),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usó tarjetas de pistas'),
                  subtitle: const Text(
                    'Los aciertos se registran como Logrado con apoyo.',
                  ),
                  value: support,
                  onChanged: (value) => update(() => support = value ?? false),
                ),
                AxiButton(
                  'Confirmar y guardar',
                  onPressed: () async {
                    try {
                      await widget.store.confirmScan(
                        '${scan['id']}',
                        answers,
                        support,
                      );
                      if (context.mounted) Navigator.pop(context);
                      if (mounted) setState(() {});
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text('$e')));
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escanear hojas')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const AxiTitle('Del papel al acompañamiento', size: 29),
        const SizedBox(height: 8),
        const Text(
          'Fotografía la hoja, recorta solo las respuestas y guárdala. Podrás enviarla a Gemini cuando tengas conexión con la escuela.',
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<dynamic>(
          initialValue: assignment?['id'],
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Prueba en papel'),
          items: widget.store.assignments
              .where((a) => a['modality'] == 'paper')
              .map(
                (a) => DropdownMenuItem(
                  value: a['id'],
                  child: Text('${a['title']}', overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: busy
              ? null
              : (id) => setState(
                  () => assignment = widget.store.assignments.firstWhere(
                    (a) => a['id'] == id,
                  ),
                ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<dynamic>(
          initialValue: student?['id'],
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Alumno · se queda en este teléfono',
          ),
          items: widget.store.students
              .map(
                (s) => DropdownMenuItem(
                  value: s['id'],
                  child: Text(
                    '${s['name'] ?? s['displayName']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: busy
              ? null
              : (id) => setState(
                  () => student = widget.store.students.firstWhere(
                    (s) => s['id'] == id,
                  ),
                ),
        ),
        const SizedBox(height: 18),
        AxiButton(
          'Fotografiar hoja',
          icon: Icons.document_scanner_outlined,
          onPressed: busy ? null : () => _capture(ImageSource.camera),
        ),
        const SizedBox(height: 8),
        AxiButton(
          'Elegir fotografía',
          secondary: true,
          icon: Icons.photo_library_outlined,
          onPressed: busy ? null : () => _capture(ImageSource.gallery),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(12),
            child: LinearProgressIndicator(),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              error!,
              style: const TextStyle(color: Color(0xFF8A352F)),
            ),
          ),
        const SizedBox(height: 20),
        const SectionHeader('Guardadas en este teléfono'),
        if (widget.store.scans.isEmpty)
          const AxiCard(
            child: Text(
              'Aquí aparecerán tus recortes. No necesitas internet para guardarlos.',
            ),
          ),
        for (final scan in widget.store.scans.reversed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AxiCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${scan['questionCount']} reactivos · ${scan['createdAt'].toString().split('T').first}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(switch (scan['status']) {
                    'confirmed' =>
                      widget.store.isDemo
                          ? 'Confirmada · solo en este teléfono'
                          : widget.store.outbox.any(
                              (op) =>
                                  '${op['path']}'.endsWith(
                                    '/capture/${scan['studentId']}',
                                  ) &&
                                  '${op['path']}'.contains(
                                    '/${scan['assignmentId']}/',
                                  ),
                            )
                          ? 'Confirmada · pendiente de sincronizar'
                          : 'Confirmada · guardada en la escuela',
                    'needs_review' =>
                      'Lectura lista · revisión docente pendiente',
                    'reading' => 'Procesando',
                    _ => 'Pendiente de conexión o de lectura',
                  }),
                  if (scan['error'] != null)
                    Text(
                      '${scan['error']}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  const SizedBox(height: 10),
                  if (scan['status'] != 'confirmed')
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (scan['status'] != 'needs_review')
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => _read(scan),
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: const Text('Procesar con Gemini'),
                          ),
                        FilledButton(
                          onPressed: busy ? null : () => _review(scan),
                          child: Text(
                            scan['status'] == 'needs_review'
                                ? 'Revisar respuestas'
                                : 'Capturar manualmente',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        const Text(
          'Privacidad: solo se envía el recorte que confirmes. Nunca incluyas el nombre, folio ni otra identificación. La foto completa no se guarda en la cola.',
          style: TextStyle(fontSize: 12, color: AxiColors.muted),
        ),
      ],
    ),
  );
}

class _CropScreen extends StatefulWidget {
  const _CropScreen({required this.bytes});
  final Uint8List bytes;
  @override
  State<_CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<_CropScreen> {
  Rect selection = const Rect.fromLTWH(.06, .30, .88, .60);
  Offset? start;
  bool confirmed = false, processing = false;
  late img.Image? decoded;
  @override
  void initState() {
    super.initState();
    decoded = img.decodeImage(widget.bytes);
    if (decoded != null) decoded = img.bakeOrientation(decoded!);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Recorta solo las respuestas')),
    body: decoded == null
        ? const Center(
            child: Text('La fotografía no es compatible. Usa JPG o PNG.'),
          )
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Arrastra desde una esquina de la zona de respuestas hasta la otra. Deja fuera nombre, folio y encabezado. El área morada es lo único que se guardará.',
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth,
                      height = width * decoded!.height / decoded!.width;
                  Offset point(Offset p) => Offset(
                    (p.dx / width).clamp(0, 1),
                    (p.dy / height).clamp(0, 1),
                  );
                  return GestureDetector(
                    onPanStart: (event) {
                      start = point(event.localPosition);
                      setState(() => confirmed = false);
                    },
                    onPanUpdate: (event) {
                      if (start != null) {
                        setState(
                          () => selection = Rect.fromPoints(
                            start!,
                            point(event.localPosition),
                          ),
                        );
                      }
                    },
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Image.memory(
                              Uint8List.fromList(img.encodeJpg(decoded!)),
                              fit: BoxFit.fill,
                            ),
                          ),
                          Positioned(
                            left: selection.left * width,
                            top: selection.top * height,
                            width: selection.width * width,
                            height: selection.height * height,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AxiColors.primary.withValues(alpha: .18),
                                border: Border.all(
                                  color: AxiColors.primary,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: confirmed,
                onChanged: (v) => setState(() => confirmed = v ?? false),
                title: const Text(
                  'Confirmo que el recorte no contiene nombres, folios ni datos personales.',
                ),
              ),
              AxiButton(
                processing ? 'Guardando recorte…' : 'Guardar solo este recorte',
                onPressed:
                    !confirmed ||
                        processing ||
                        selection.width < .03 ||
                        selection.height < .03
                    ? null
                    : () async {
                        setState(() => processing = true);
                        try {
                          final crop = await compute(anonymousCrop, {
                            'bytes': widget.bytes,
                            'rect': [
                              selection.left,
                              selection.top,
                              selection.width,
                              selection.height,
                            ],
                          });
                          if (context.mounted) Navigator.pop(context, crop);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text('$e')));
                            setState(() => processing = false);
                          }
                        }
                      },
              ),
            ],
          ),
  );
}
