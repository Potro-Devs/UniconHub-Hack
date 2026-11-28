import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../widgets/mascot.dart';
import '../features/file_exchange.dart';
import 'shared.dart';

const _groups = [
  ['1.º A', 'Mtra. Ana Ruiz', 32, 94, 19, 63, 58, 'Valor posicional'],
  ['2.º A', 'Mtro. Jorge Salas', 38, 89, 21, 57, 62, 'Multiplicación'],
  ['3.º A', 'Mtra. Laura Méndez', 45, 71, 33, 49, 55, 'Multiplicación'],
  ['3.º B', 'Mtra. Paola Núñez', 40, 82, 28, 47, 64, 'Fracciones'],
  ['4.º A', 'Mtro. Ricardo Vega', 39, 64, 31, 41, 59, 'Fracciones'],
  [
    '5.º A',
    'Mtra. Lucía Ortega',
    40,
    75,
    24,
    54,
    66,
    'Resolución de problemas',
  ],
  ['6.º A', 'Mtro. Tomás Aguilar', 38, 58, 22, 56, 63, 'Fracciones'],
];

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.store});
  final AxiStore store;
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int tab = 0, chip = 0;
  final scroll = ScrollController();
  bool get supervisor => widget.store.role == 'supervisor';
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AxiColors.bg,
    body: SafeArea(
      child: Column(
        children: [
          Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AxiColors.border)),
            ),
            child: Row(
              children: [
                const Mascot(size: 36),
                const SizedBox(width: 9),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AxiColors.bg,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Text(
                    supervisor ? 'Supervisión' : 'Dirección',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                const Spacer(),
                const Text(
                  'ES',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  tooltip: 'Mi perfil',
                  onSelected: (v) {
                    if (v == 'logout') widget.store.logout();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'logout',
                      child: Text('Cerrar sesión'),
                    ),
                  ],
                  child: AvatarBadge(supervisor ? 'SZ' : 'DE', size: 38),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              child: !widget.store.isDemo
                  ? _liveAdmin()
                  : [_panel, _teachers, _promote, _transfers][tab](),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AxiColors.border)),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => tab = i);
                        if (scroll.hasClients) scroll.jumpTo(0);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: tab == i
                              ? AxiColors.lilac
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              [
                                Icons.bar_chart_outlined,
                                Icons.groups_outlined,
                                Icons.star_outline,
                                Icons.description_outlined,
                              ][i],
                              size: 23,
                              color: tab == i
                                  ? AxiColors.primary
                                  : AxiColors.muted,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ['Panel', 'Docentes', 'Promover', 'Traslados'][i],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tab == i
                                    ? AxiColors.primary
                                    : AxiColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  Widget _panel() => spaced([
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                supervisor ? 'PANEL DE LA ZONA' : 'PANEL DE LA ESCUELA',
                style: const TextStyle(
                  color: AxiColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 4),
              AxiTitle(
                supervisor ? 'Zona escolar Demo' : 'Escuela Primaria Demo',
                size: 28,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: _report,
          icon: const Icon(Icons.description_outlined, size: 19),
          label: const Text('PDF'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    ),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in [
          'Ciclo 2026–2027',
          '7 grupos',
          '7 docentes',
          'Último diagnóstico: 25 nov',
        ])
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AxiColors.border),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(t, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < 5; i++) ...[
            AxiChip(
              [
                'Resumen',
                'Campos formativos',
                'Habilidades',
                'Grupos',
                'Errores típicos',
              ][i],
              selected: chip == i,
              onTap: () => setState(() => chip = i),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    ),
    ...[_summary, _fields, _skills, _groupCards, _errors][chip](),
    const Text(
      'Vista de demostración del diseño · agregados ficticios. No contiene nombres ni expedientes de alumnos.',
      style: TextStyle(color: AxiColors.muted, fontSize: 12, height: 1.4),
    ),
  ]);
  List<Widget> _summary() => [
    LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < 4; i++)
            SizedBox(
              width: (constraints.maxWidth - 10) / 2,
              child: AxiCard(
                padding: const EdgeInsets.all(14),
                child: spaced([
                  Icon(
                    [
                      Icons.groups_outlined,
                      Icons.edit_outlined,
                      Icons.auto_awesome_outlined,
                      Icons.menu_book_outlined,
                    ][i],
                    size: 24,
                    color: AxiColors.primary,
                  ),
                  Text(
                    [
                      'Alumnos inscritos',
                      'Con diagnóstico',
                      'Necesitan apoyo',
                      'Temario visto',
                    ][i],
                    style: const TextStyle(
                      color: AxiColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  AxiTitle(['272', '78%', '64', '46%'][i], size: 31),
                  if (i > 0)
                    LinearProgressIndicator(
                      value: [0.0, .78, .24, .46][i],
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(5),
                      color: AxiColors.primary,
                      backgroundColor: AxiColors.bg,
                    ),
                  Text(
                    [
                      'En 7 grupos',
                      '212 de 272 alumnos',
                      '24% · en al menos una habilidad',
                      'Promedio de los grupos',
                    ][i],
                    style: const TextStyle(
                      color: AxiColors.muted,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ], gap: 5),
              ),
            ),
        ],
      ),
    ),
    const AxiTitle('Prioridades del mes', size: 23),
    for (final p in [
      [
        'Fracciones en 3.º y 4.º',
        '42% de los alumnos evaluados necesitan apoyo. El error más común: sumar numeradores y denominadores.',
        'Proponer en el CTE una secuencia con material concreto.',
      ],
      [
        '3.º A tiene una prueba en papel sin capturar',
        'Fracciones · prueba 1 lleva ${widget.store.data['paperCaptured'] ?? 12} de 45 hojas.',
        'Acordar con la docente una fecha de captura.',
      ],
      [
        'Multiplicación mejoró en 2.º A',
        'Subió 11 puntos de dominio autónomo desde octubre.',
        'Compartir en el CTE la actividad que aplicaron.',
      ],
    ])
      AxiCard(
        child: spaced([
          Text(
            p[0],
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          Text(
            p[1],
            style: const TextStyle(
              color: AxiColors.muted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AxiColors.lilac,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              p[2],
              style: const TextStyle(
                color: AxiColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ]),
      ),
    AxiCard(
      color: AxiColors.cream,
      child: spaced([
        const AxiTitle('Un siguiente paso, juntos', size: 22),
        const Text(
          'El CTE puede convertir estos patrones en acuerdos de acompañamiento para toda la escuela.',
          style: TextStyle(color: AxiColors.muted, height: 1.4),
        ),
        AxiButton(
          widget.store.data['cteAgreement'] == true
              ? '✓ Acuerdo guardado'
              : 'Guardar acuerdo para el CTE',
          onPressed: () => widget.store.setValue('cteAgreement', true),
        ),
      ]),
    ),
  ];
  List<Widget> _fields() => [
    for (final field in [
      [
        'Saberes y pensamiento científico',
        52,
        'Valor posicional · Multiplicación · Fracciones · Resolución de problemas',
        208,
      ],
      ['Lenguajes', 61, 'Comprensión lectora', 196],
    ])
      AxiCard(
        child: spaced([
          AxiTitle('${field[0]}', size: 22),
          Text(
            '${field[2]}',
            style: const TextStyle(
              color: AxiColors.muted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          SkillBar(
            'Dominio autónomo',
            field[1] as num,
            note: '${field[3]} alumnos con dato',
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    flex: [18, 29, 35, 18][i],
                    child: Container(height: 10, color: AxiColors.levels[i]),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 9,
            runSpacing: 5,
            children: [
              for (final label in [
                'Necesita apoyo',
                'En proceso',
                'Logrado',
                'Dominado',
              ])
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: AxiColors.muted),
                ),
            ],
          ),
        ]),
      ),
    for (final field in [
      'Ética, naturaleza y sociedades',
      'De lo humano y lo comunitario',
    ])
      AxiCard(
        color: AxiColors.bg,
        child: spaced([
          AxiTitle(field, size: 21),
          const Text(
            'Aún sin datos de diagnóstico',
            style: TextStyle(color: AxiColors.muted),
          ),
          const Text(
            'Este campo no se infiere a partir de otras habilidades.',
            style: TextStyle(color: AxiColors.muted, fontSize: 13),
          ),
        ]),
      ),
  ];
  List<Widget> _skills() => [
    for (final s in [
      [
        'Valor posicional',
        66,
        'Se trabaja de 1.º a 6.º · 28 alumnos necesitan apoyo · 205 con dato',
      ],
      [
        'Comprensión lectora',
        61,
        'Se trabaja de 1.º a 6.º · 22 alumnos necesitan apoyo · 196 con dato',
      ],
      [
        'Multiplicación',
        49,
        'Se trabaja de 2.º a 6.º · 41 alumnos necesitan apoyo · 171 con dato',
      ],
      [
        'Resolución de problemas',
        44,
        'Se trabaja de 1.º a 6.º · 47 alumnos necesitan apoyo · 188 con dato',
      ],
      [
        'Fracciones',
        31,
        'Se trabaja de 3.º a 6.º · 57 alumnos necesitan apoyo · 112 con dato',
      ],
    ])
      AxiCard(child: SkillBar('${s[0]}', s[1] as num, note: '${s[2]}')),
  ];
  List<Widget> _groupCards() => [
    for (final g in _groups)
      AxiCard(
        child: spaced([
          Row(
            children: [
              Expanded(child: AxiTitle('${g[0]}', size: 25)),
              Text(
                '${g[2]} alumnos',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ],
          ),
          Text('${g[1]}', style: const TextStyle(color: AxiColors.muted)),
          Text(
            '${g[3]}% con diagnóstico · ${g[4]}% necesitan apoyo',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          SkillBar('Saberes', g[5] as num),
          SkillBar('Lenguajes', g[6] as num),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AxiColors.lilac,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Prioridad: ${g[7]}',
              style: const TextStyle(
                color: AxiColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ]),
      ),
  ];
  List<Widget> _errors() => [
    for (final e in [
      [
        'Fracciones',
        'Suma numeradores y denominadores (1/2 + 1/4 = 2/6).',
        46,
        4,
      ],
      [
        'Multiplicación',
        'Suma los factores en lugar de multiplicar (3 × 4 = 7).',
        38,
        5,
      ],
      [
        'Valor posicional',
        'Escribe las cifras como se oyen (doscientos cinco = 2005).',
        27,
        3,
      ],
      [
        'Comprensión lectora',
        'Elige una idea del texto que no responde la pregunta.',
        21,
        4,
      ],
    ])
      AxiCard(
        child: spaced([
          AxiTitle('${e[0]}', size: 23),
          Text('${e[1]}', style: const TextStyle(fontSize: 15, height: 1.4)),
          Text(
            '${e[2]} alumnos en ${e[3]} grupos',
            style: const TextStyle(color: AxiColors.muted, fontSize: 13),
          ),
          LinearProgressIndicator(
            value: (e[2] as int) / 46,
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
            color: AxiColors.primary,
            backgroundColor: AxiColors.bg,
          ),
        ]),
      ),
  ];
  Widget _teachers() => spaced([
    const SectionHeader(
      'Docentes',
      subtitle: 'Acompañamiento y cobertura por grupo.',
    ),
    for (var i = 0; i < _groups.length; i++)
      AxiCard(
        child: spaced([
          Row(
            children: [
              AvatarBadge(
                initialsOf(
                  '${_groups[i][1]}'.replaceFirst(RegExp(r'^Mtr[ao]\. '), ''),
                ),
                color: [
                  AxiColors.coral,
                  AxiColors.yellow,
                  AxiColors.teal,
                  AxiColors.lilac,
                ][i % 4],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_groups[i][1]}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${_groups[i][0]} · ${[4, 4, 3, 5, 2, 3, 1][i]} de 5 habilidades con diagnóstico',
                      style: const TextStyle(
                        color: AxiColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: [.8, .8, .6, 1.0, .4, .6, .2][i],
            minHeight: 7,
            color: AxiColors.primary,
            backgroundColor: AxiColors.bg,
            borderRadius: BorderRadius.circular(5),
          ),
        ]),
      ),
    const Text(
      'Datos ficticios de la demostración. Las cuentas reales se administran desde el servidor de la escuela.',
      style: TextStyle(color: AxiColors.muted, fontSize: 13),
    ),
  ]);
  Widget _promote() => spaced([
    const SectionHeader(
      'Promover al siguiente ciclo',
      subtitle: 'El historial acompaña a cada alumno.',
    ),
    const AxiCard(
      color: AxiColors.cream,
      child: Text(
        'VISTA DE EJEMPLO · La promoción masiva está prevista en el roadmap. Esta pantalla no modifica las inscripciones.',
        style: TextStyle(
          color: Color(0xFF805615),
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
      ),
    ),
    AxiCard(
      child: spaced([
        const Text(
          '2026–2027 → 2027–2028',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        for (var i = 0; i < _groups.length; i++) ...[
          if (i > 0) const Divider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_groups[i][0]}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const Icon(Icons.arrow_forward, size: 18, color: AxiColors.muted),
              Expanded(
                child: Text(
                  i == 6
                      ? 'Egresa'
                      : i == 3
                      ? '4.º B'
                      : '${i == 0
                            ? 2
                            : i == 1
                            ? 3
                            : i == 2
                            ? 4
                            : i == 4
                            ? 5
                            : 6}.º A',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${_groups[i][2]} alumnos',
                style: const TextStyle(color: AxiColors.muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ]),
    ),
    const AxiButton('Revisar promoción del ciclo', onPressed: null),
  ]);
  Widget _transfers() => spaced([
    const SectionHeader(
      'Traslados',
      subtitle: 'Un historial que puede acompañar su camino.',
    ),
    const AxiCard(
      color: AxiColors.cream,
      child: Text(
        'VISTA DE EJEMPLO · Los traslados entre escuelas estarán disponibles en una siguiente etapa.',
        style: TextStyle(
          color: Color(0xFF805615),
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
      ),
    ),
    for (final t in [
      ['Mateo Ramírez', '3.º A → Escuela Benito Juárez', 'Por enviar'],
      [
        'Lucía Domínguez',
        'Llega a 4.º A desde Escuela Hidalgo',
        'Historial recibido',
      ],
      ['Andrés Castillo', '5.º A → Escuela Morelos', 'Enviado'],
    ])
      AxiCard(
        child: spaced([
          Text(
            t[0],
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          Text(
            t[1],
            style: const TextStyle(color: AxiColors.muted, fontSize: 14),
          ),
          AxiChip(t[2]),
        ]),
      ),
  ]);
  Widget _liveAdmin() {
    final raw = widget.store.data['schoolAnalytics'];
    final data = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final school = Map<String, dynamic>.from(data['school'] as Map? ?? {});
    final summary = Map<String, dynamic>.from(data['summary'] as Map? ?? {});
    final groups = AxiStore.maps(data['groups']);
    final teachers = AxiStore.maps(data['teachers']);
    if (tab >= 2) {
      return spaced([
        SectionHeader(
          tab == 2 ? 'Promover al siguiente ciclo' : 'Traslados',
          subtitle: 'El historial permanece en la escuela.',
        ),
        const AxiCard(
          color: AxiColors.cream,
          child: Text(
            'Esta función forma parte de una siguiente etapa. Las inscripciones y los historiales no se modifican desde esta vista.',
          ),
        ),
        if (tab == 2)
          for (final group in groups)
            AxiCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${group['name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    '${group['studentCount'] ?? 0} alumnos',
                    style: const TextStyle(color: AxiColors.muted),
                  ),
                ],
              ),
            ),
      ]);
    }
    if (tab == 1) {
      return spaced([
        const SectionHeader(
          'Docentes',
          subtitle: 'Cobertura real de los grupos del ciclo actual.',
        ),
        for (final teacher in teachers)
          AxiCard(
            child: spaced([
              Row(
                children: [
                  AvatarBadge(initialsOf('${teacher['name'] ?? 'Docente'}')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${teacher['name'] ?? 'Docente'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                (teacher['groups'] as List? ?? []).join(' · '),
                style: const TextStyle(color: AxiColors.muted),
              ),
              _serverMetric('Con diagnóstico', teacher['evidencePercentage']),
              Text(
                '${teacher['studentCount'] ?? 0} alumnos · ${teacher['needsSupportCount'] ?? 0} necesitan apoyo',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ]),
          ),
        if (teachers.isEmpty)
          const AxiCard(
            child: Text('Todavía no hay docentes con datos descargados.'),
          ),
      ]);
    }
    return spaced([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  supervisor ? 'PANEL DE LA ZONA' : 'PANEL DE LA ESCUELA',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: AxiColors.primary,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 5),
                AxiTitle('${school['name'] ?? 'Mi escuela'}', size: 28),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: data.isEmpty ? null : _report,
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('PDF'),
          ),
        ],
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          AxiChip('Ciclo ${school['schoolYear'] ?? 'actual'}'),
          AxiChip('${summary['groupCount'] ?? 0} grupos'),
          AxiChip('${summary['teacherCount'] ?? 0} docentes'),
        ],
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < 5; i++) ...[
              AxiChip(
                [
                  'Resumen',
                  'Campos formativos',
                  'Habilidades',
                  'Grupos',
                  'Errores típicos',
                ][i],
                selected: chip == i,
                onTap: () => setState(() => chip = i),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
      if (data.isEmpty)
        const AxiCard(
          child: Text(
            'Sin datos descargados. Conéctate a la red de la escuela y sincroniza.',
          ),
        ),
      if (data.isNotEmpty && chip == 0) ...[
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final metric in [
                [
                  'Alumnos inscritos',
                  '${summary['studentCount'] ?? 0}',
                  'En ${summary['groupCount'] ?? 0} grupos',
                ],
                [
                  'Con diagnóstico',
                  '${_fmt(summary['evidencePercentage'])}%',
                  '${summary['evaluatedStudentCount'] ?? 0} alumnos',
                ],
                [
                  'Necesitan apoyo',
                  '${summary['needsSupportCount'] ?? 0}',
                  '${_fmt(summary['needsSupportPercentage'])}% en alguna habilidad',
                ],
                [
                  'Temario visto',
                  '${_fmt(summary['coveragePercentage'])}%',
                  'Promedio de los grupos',
                ],
              ])
                SizedBox(
                  width: (constraints.maxWidth - 10) / 2,
                  child: AxiCard(
                    padding: const EdgeInsets.all(14),
                    child: spaced([
                      Text(
                        metric[0],
                        style: const TextStyle(
                          color: AxiColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      AxiTitle(metric[1], size: 32),
                      Text(
                        metric[2],
                        style: const TextStyle(
                          color: AxiColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ], gap: 7),
                  ),
                ),
            ],
          ),
        ),
        const AxiTitle('Prioridades del mes', size: 23),
        for (final priority in AxiStore.maps(data['priorities']))
          AxiCard(
            child: spaced([
              Text(
                '${priority['title'] ?? 'Siguiente paso'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              Text(
                '${priority['detail'] ?? priority['description'] ?? ''}',
                style: const TextStyle(color: AxiColors.muted, height: 1.45),
              ),
              if (priority['action'] != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AxiColors.lilac,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(
                    '${priority['action']}',
                    style: const TextStyle(
                      color: AxiColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ]),
          ),
        if (AxiStore.maps(data['priorities']).isEmpty)
          const AxiCard(
            child: Text('Sin prioridades pendientes en los datos descargados.'),
          ),
      ],
      if (chip == 1)
        for (final field in AxiStore.maps(data['fields']))
          AxiCard(
            child: spaced([
              AxiTitle('${field['name'] ?? ''}', size: 23),
              Text(
                AxiStore.maps(field['skills'])
                    .map((v) => v['name'])
                    .join(' · '),
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
              _serverMetric(
                'Dominio autónomo',
                field['average'],
                label: '${field['label'] ?? 'Sin evaluar'}',
              ),
              Text(
                '${field['evaluatedCount'] ?? 0} alumnos con dato · ${field['needsSupportCount'] ?? 0} necesitan apoyo',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ]),
          ),
      if (chip == 2)
        for (final skill in AxiStore.maps(data['skills']))
          AxiCard(
            child: spaced([
              _serverMetric(
                '${skill['name'] ?? 'Habilidad'}',
                skill['average'],
                label: '${skill['label'] ?? 'Sin evaluar'}',
              ),
              Text(
                '${skill['grades'] ?? ''} · ${skill['evaluatedCount'] ?? 0} con dato',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
              Text(
                '${skill['needsSupportCount'] ?? 0} alumnos necesitan apoyo',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ]),
          ),
      if (chip == 3)
        for (final group in groups)
          AxiCard(
            child: spaced([
              Row(
                children: [
                  Expanded(child: AxiTitle('${group['name'] ?? ''}', size: 25)),
                  Text(
                    '${group['studentCount'] ?? 0} alumnos',
                    style: const TextStyle(
                      color: AxiColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Text(
                '${group['teacherName'] ?? 'Sin docente asignado'}',
                style: const TextStyle(color: AxiColors.muted),
              ),
              _serverMetric('Con diagnóstico', group['evidencePercentage']),
              for (final field in AxiStore.maps(group['fields']))
                _serverMetric(
                  '${field['name'] ?? ''}',
                  field['average'],
                  label: '${field['label'] ?? 'Sin evaluar'}',
                ),
              if (group['prioritySkill'] is Map)
                Text(
                  'Prioridad: ${group['prioritySkill']['name']}',
                  style: const TextStyle(
                    color: AxiColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ]),
          ),
      if (chip == 4) ...[
        for (final error in AxiStore.maps(data['typicalErrors']))
          AxiCard(
            child: spaced([
              AxiTitle(
                '${error['skillName'] ?? error['skillCode'] ?? 'Patrón conceptual'}',
                size: 23,
              ),
              Text(
                '${error['explanation'] ?? ''}',
                style: const TextStyle(fontSize: 15, height: 1.45),
              ),
              Text(
                '${error['studentCount'] ?? 0} alumnos · ${error['groupCount'] ?? 0} grupos',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ]),
          ),
        if (AxiStore.maps(data['typicalErrors']).isEmpty)
          const AxiCard(
            child: Text('Todavía no hay errores típicos registrados.'),
          ),
      ],
      AxiButton('Sincronizar', onPressed: widget.store.sync),
      const Text(
        'Solo agregados de la escuela. No se muestran expedientes individuales de alumnos.',
        style: TextStyle(color: AxiColors.muted, fontSize: 12),
      ),
    ]);
  }

  String _fmt(dynamic value) =>
      value is num ? value.toStringAsFixed(value % 1 == 0 ? 0 : 1) : '—';
  Widget _serverMetric(String title, dynamic value, {String? label}) =>
      value is num
      ? SkillBar(title, value, note: label)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 5),
            Text(
              label ?? 'Sin evaluar',
              style: const TextStyle(color: AxiColors.muted),
            ),
          ],
        );
  Future<void> _report() async {
    final lines = widget.store.isDemo
        ? <String>[
            '$appName - Panel de la escuela',
            'Escuela Primaria Demo - Ciclo 2026-2027',
            '',
            '272 alumnos inscritos en 7 grupos',
            '78% con diagnostico (212 de 272 alumnos)',
            '64 alumnos necesitan apoyo en al menos una habilidad',
            '46% del temario visto',
            '',
            'Prioridades del mes',
            '1. Fracciones en tercero y cuarto.',
            '2. Completar la captura de las pruebas en papel.',
            '3. Compartir las actividades que ayudaron al grupo.',
            '',
            'DATOS FICTICIOS DE LA DEMOSTRACION.',
            'Este informe no contiene expedientes individuales.',
          ]
        : <String>[
            '$appName - Panel de la escuela',
            '${(widget.store.data['schoolAnalytics'] as Map?)?['school']?['name'] ?? 'Escuela'}',
            'Ciclo ${(widget.store.data['schoolAnalytics'] as Map?)?['school']?['schoolYear'] ?? 'actual'}',
            '',
            'Alumnos inscritos: ${(widget.store.data['schoolAnalytics'] as Map?)?['summary']?['studentCount'] ?? 0}',
            'Con diagnostico: ${_fmt((widget.store.data['schoolAnalytics'] as Map?)?['summary']?['evidencePercentage'])}%',
            'Necesitan apoyo: ${(widget.store.data['schoolAnalytics'] as Map?)?['summary']?['needsSupportCount'] ?? 0}',
            'Temario visto: ${_fmt((widget.store.data['schoolAnalytics'] as Map?)?['summary']?['coveragePercentage'])}%',
            '',
            'Resumen agregado. Sin expedientes individuales de alumnos.',
          ];
    try {
      await FileExchange.shareBytes(
        _reportPdf(lines),
        widget.store.isDemo
            ? 'axi-resumen-escuela-demo.pdf'
            : 'axi-resumen-escuela.pdf',
        'application/pdf',
      );
      await widget.store.setValue('schoolReportPrepared', true);
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          'No se pudo compartir el informe. Intenta guardar otra vez.',
        );
      }
    }
  }

  Uint8List _reportPdf(List<String> lines) {
    String escape(String text) => text
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
    final entries = lines.map((line) => '(${escape(line)}) Tj T*').join(' ');
    final stream = 'BT /F1 13 Tf 48 744 Td 20 TL $entries ET';
    final objects = [
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Length ${latin1.encode(stream).length} >>\nstream\n$stream\nendstream',
    ];
    final output = BytesBuilder();
    void append(String text) => output.add(latin1.encode(text));
    append('%PDF-1.4\n');
    final offsets = <int>[0];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(output.length);
      append('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    final xref = output.length;
    append('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final offset in offsets.skip(1)) {
      append('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    append(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
    );
    return output.takeBytes();
  }
}
