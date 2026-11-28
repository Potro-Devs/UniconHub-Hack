import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../widgets/mascot.dart';
import 'shared.dart';

class AccessScreen extends StatefulWidget {
  const AccessScreen({super.key, required this.store});
  final AxiStore store;
  @override
  State<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends State<AccessScreen> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false, hidePassword = true;
  String? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final ok = await widget.store.signIn(email.text.trim(), password.text);
      if (!ok && mounted) {
        setState(
          () =>
              error = 'Revisa tu correo, contraseña y conexión con la escuela.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = 'No pudimos conectar. Revisa la dirección del servidor o usa la demostración sin conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> demo(String role) async {
    // Primero la base de datos de la escuela (la misma de la web); sin servidor, demo local.
    if (['teacher', 'director', 'student'].contains(role)) {
      setState(() {
        busy = true;
        error = null;
      });
      try {
        await widget.store.quickLogin(role);
        return;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sin conexión con el servidor: abrimos la demostración local.',
              ),
            ),
          );
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
    await widget.store.setRole(role);
    if (role == 'student' && widget.store.students.isNotEmpty) {
      await widget.store.chooseStudent(widget.store.students.first);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AxiColors.bg,
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              // El lila llega hasta arriba, detrás de la barra de estado.
              padding: EdgeInsets.fromLTRB(
                22,
                10 + MediaQuery.paddingOf(context).top,
                22,
                26,
              ),
              decoration: const BoxDecoration(
                color: AxiColors.lilac,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(36),
                ),
              ),
              child: spaced([
                Row(
                  children: [
                    const Mascot(size: 40),
                    const SizedBox(width: 8),
                    const AxiTitle(appName, size: 26),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                      ),
                      child: const Text(
                        'Español  ▾',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 16,
                        color: AxiColors.primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Cada descubrimiento cuenta',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AxiColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: AxiTitle(
                        'Aprender es una gran aventura.',
                        size: 34,
                      ),
                    ),
                    Mascot(size: 122),
                  ],
                ),
                const Text(
                  'Un lugar para descubrir lo que sabes, pedir ayuda y seguir creciendo.',
                  style: TextStyle(
                    color: AxiColors.muted,
                    fontSize: 16,
                    height: 1.45,
                  ),
                ),
              ], gap: 12),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 34),
              child: spaced([
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFD5D0F5),
                      width: 2,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0xFFD5D0F5), offset: Offset(0, 4)),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AxiColors.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AxiTitle('¡Soy alumno!', size: 21),
                            SizedBox(height: 3),
                            Text(
                              'Tengo el código de mi grupo.',
                              style: TextStyle(
                                color: AxiColors.muted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 112,
                        child: AxiButton(
                          'Entrar a aprender',
                          onPressed: () async {
                            await widget.store.setRole('student');
                            await widget.store.setValue('studentJoined', false);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                AxiCard(
                  padding: const EdgeInsets.all(18),
                  child: spaced([
                    const Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AxiColors.lilac,
                          radius: 23,
                          child: Icon(
                            Icons.menu_book_outlined,
                            color: AxiColors.primary,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AxiTitle('Mi espacio docente', size: 21),
                              Text(
                                'Conoce a tu grupo. Acompaña cada avance.',
                                style: TextStyle(
                                  color: AxiColors.muted,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    _field(
                      'Correo electrónico',
                      email,
                      'tu@escuela.mx',
                      emailType: true,
                    ),
                    _field(
                      'Contraseña',
                      password,
                      'Escribe tu contraseña',
                      secret: true,
                    ),
                    if (error != null)
                      Text(
                        error!,
                        style: const TextStyle(color: Color(0xFF9E422F)),
                      ),
                    AxiButton(
                      busy ? 'Conectando…' : 'Entrar a mi grupo',
                      onPressed: busy ? null : login,
                    ),
                    const Divider(color: AxiColors.border, height: 20),
                    const Text(
                      'EXPLORA LA DEMOSTRACIÓN',
                      style: TextStyle(
                        color: AxiColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final r in [
                          ['teacher', 'Docente'],
                          ['director', 'Directivo'],
                          ['student', 'Alumno'],
                        ]) ...[
                          if (r[0] != 'teacher') const SizedBox(width: 6),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                side: const BorderSide(
                                  color: Color(0xFFC9D1E0),
                                ),
                              ),
                              onPressed: () => demo(r[0]),
                              child: Text(
                                'Entrar como ${r[1]}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AxiColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    TextButton(
                      onPressed: () => demo('supervisor'),
                      child: const Text('Entrar como Supervisor · demo'),
                    ),
                  ], gap: 14),
                ),
                const AxiCard(
                  color: AxiColors.cream,
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.star_border, color: Color(0xFF805615)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'A tu ritmo. Con una pista cuando la necesites.',
                          style: TextStyle(
                            color: Color(0xFF805615),
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Un espacio seguro para aprender, sin prisas ni comparaciones.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AxiColors.muted, fontSize: 14),
                ),
                SponsorStrip(store: widget.store),
                TextButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (context) {
                      final url = TextEditingController(
                        text: widget.store.apiBase,
                      );
                      return AlertDialog(
                        title: const Text('Servidor de la escuela'),
                        content: TextField(
                          controller: url,
                          decoration: const InputDecoration(
                            hintText: 'http://192.168.1.10:3000',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancelar'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await widget.store.setValue(
                                'apiBase',
                                url.text.trim(),
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
                            child: const Text('Guardar'),
                          ),
                        ],
                      );
                    },
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Conexión con mi escuela'),
                ),
              ], gap: 16),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _field(
    String label,
    TextEditingController controller,
    String hint, {
    bool secret = false,
    bool emailType = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        obscureText: secret && hidePassword,
        keyboardType: emailType
            ? TextInputType.emailAddress
            : TextInputType.text,
        autocorrect: !secret,
        decoration: InputDecoration(
          hintText: hint,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFC9D1E0)),
          ),
          suffixIcon: secret
              ? IconButton(
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                  icon: Icon(
                    hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                )
              : null,
        ),
      ),
    ],
  );
}


/// Franja pequeña de patrocinadores de contenido (misma carpeta del servidor que la web).
/// Sin servidor o sin marcas configuradas no ocupa espacio.
class SponsorStrip extends StatefulWidget {
  const SponsorStrip({super.key, required this.store});
  final AxiStore store;
  @override
  State<SponsorStrip> createState() => _SponsorStripState();
}

class _SponsorStripState extends State<SponsorStrip> {
  List<Map<String, dynamic>> sponsors = [];

  @override
  void initState() {
    super.initState();
    widget.store
        .request(
          '/demo-sponsors',
          auth: false,
          timeout: const Duration(seconds: 6),
        )
        .then((list) {
          if (mounted) setState(() => sponsors = AxiStore.maps(list));
        })
        .catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    if (sponsors.isEmpty) return const SizedBox.shrink();
    final base = Uri.parse(widget.store.apiBase);
    return Semantics(
      label: 'Patrocinadores de contenido educativo',
      child: Column(
        children: [
          const Text(
            'Juegos de práctica posibles gracias a',
            style: TextStyle(color: AxiColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 10,
            children: [
              for (final s in sponsors)
                Opacity(
                  opacity: 0.75,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0, 0, 0, 1, 0,
                    ]),
                    child: Image.network(
                      base.resolve('${s['logoUrl']}').toString(),
                      height: 26,
                      width: 90,
                      fit: BoxFit.contain,
                      semanticLabel: '${s['name'] ?? 'Patrocinador'}',
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Demostración · sin convenio real',
            style: TextStyle(color: AxiColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
