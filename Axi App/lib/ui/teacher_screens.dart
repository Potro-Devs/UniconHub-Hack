import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../widgets/mascot.dart';
import 'shared.dart';

const _skillNames = {
  'mult': 'Multiplicación',
  'pv': 'Valor posicional',
  'read': 'Comprensión lectora',
  'prob': 'Resolución de problemas',
};
const _contents = [
  ['Números hasta el 1 000', 'Valor posicional'],
  ['Sumas y restas con transformación', 'Resolución de problemas'],
  ['Multiplicación como grupos iguales', 'Multiplicación'],
  ['Medios, cuartos y octavos', 'Fracciones'],
  ['Ideas principales de un texto informativo', 'Comprensión lectora'],
  ['Problemas de reparto', 'Resolución de problemas'],
];
String _name(Map<String, dynamic> st) =>
    '${st['name'] ?? st['n'] ?? st['displayName'] ?? '${st['firstNames'] ?? ''} ${st['lastNames'] ?? ''}'}'
        .trim();
num? _scoreOrNull(Map<String, dynamic> st, String skill) {
  final source = st['skills'];
  const codes = {
    'mult': 'multiplication',
    'pv': 'place_value',
    'read': 'reading_comprehension',
    'prob': 'problem_solving',
  };
  dynamic value;
  if (source is List) {
    final rows = source.whereType<Map>().where(
      (e) => e['code'] == codes[skill],
    );
    value = rows.firstOrNull?['masteryPercentage'];
  } else if (source is Map) {
    value = source[skill];
  } else {
    value = st[skill] ?? st['autonomous'] ?? st['mastery'];
  }
  return value is num ? value : null;
}

num _score(Map<String, dynamic> st, String skill) =>
    _scoreOrNull(st, skill) ?? 0;

class TeacherScreen extends StatefulWidget {
  const TeacherScreen({
    super.key,
    required this.store,
    required this.onScan,
    required this.onProfile,
  });
  final AxiStore store;
  final VoidCallback onScan, onProfile;
  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  int tab = 0;
  String skill = 'mult';
  bool only = false, capture = false;
  Map<String, dynamic>? profile;
  Map<String, dynamic>? loadedProfile;
  bool profileLoading = false;
  String? profileError;
  final scroll = ScrollController();
  Map<int, String> answers = {};
  bool support = false, saving = false;
  int captureIndex = 0;
  AxiStore get store => widget.store;
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void go(int value) {
    setState(() {
      tab = value;
      profile = null;
      capture = false;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  List<String> get statuses =>
      (store.data['curriculumStatus'] as List?)
          ?.map((e) => e.toString())
          .toList() ??
      ['seen', 'seen', 'progress', 'progress', 'pending', 'pending'];
  List<Map<String, dynamic>> get students {
    final analytics = store.data['analytics'];
    if (!store.isDemo && analytics is Map && analytics['students'] is List) {
      return AxiStore.maps(analytics['students']);
    }
    return store.students;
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
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(25),
                    onTap: _chooseGroup,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AxiColors.bg,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                store.groupLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const Icon(Icons.expand_more, size: 18),
                            ],
                          ),
                          Text(
                            store.schoolYear,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AxiColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'ES',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: widget.onProfile,
                  borderRadius: BorderRadius.circular(30),
                  child: AvatarBadge(initialsOf(store.teacherName), size: 38),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              child: profile != null
                  ? _profile()
                  : capture
                  ? _capture()
                  : [_home, _map, _curriculum, _paper, _more][tab](),
            ),
          ),
          _nav(),
        ],
      ),
    ),
  );
  Widget _nav() => Container(
    padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AxiColors.border)),
    ),
    child: Row(
      children: [
        for (var i = 0; i < 5; i++)
          Expanded(
            child: InkWell(
              onTap: () => go(i),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: tab == i ? AxiColors.lilac : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      [
                        Icons.groups_outlined,
                        Icons.bar_chart_outlined,
                        Icons.menu_book_outlined,
                        Icons.description_outlined,
                        Icons.table_restaurant_outlined,
                      ][i],
                      size: 22,
                      color: tab == i ? AxiColors.primary : AxiColors.muted,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ['Grupos', 'Mapa', 'Temario', 'Papel', 'Más'][i],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tab == i ? AxiColors.primary : AxiColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
  Widget _home() {
    if (!store.isDemo) return _liveHome();
    return spaced([
      SectionHeader(
        'Hola, ${firstName(store.teacherName)}',
        subtitle: 'Un siguiente paso para cada alumno.',
      ),
      AxiCard(
        child: spaced([
          const Text(
            'ACTIVIDAD SUGERIDA',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AxiColors.primary,
              fontSize: 12,
              letterSpacing: 1,
            ),
          ),
          const AxiTitle('Repartos en grupos iguales', size: 24),
          const Text(
            'Usa fichas y recipientes para construir grupos iguales antes de escribir la multiplicación.',
            style: TextStyle(color: AxiColors.muted, height: 1.45),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Mascot(size: 74, mood: 'pista'),
              const SizedBox(width: 9),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AxiColors.lilac,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Observar cómo reparte cada alumno te ayuda a entender su siguiente paso.',
                    style: TextStyle(fontSize: 14, height: 1.35),
                  ),
                ),
              ),
            ],
          ),
          AxiButton(
            store.data['activityApplied'] == true
                ? '✓ Registrada hoy'
                : 'La apliqué con el grupo',
            onPressed: () => store.setValue('activityApplied', true),
          ),
          AxiButton(
            'Ver mapa del grupo',
            secondary: true,
            onPressed: () => go(1),
          ),
        ]),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => go([2, 3, 1][i]),
                borderRadius: BorderRadius.circular(18),
                child: AxiCard(
                  padding: const EdgeInsets.all(12),
                  child: spaced([
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AxiColors.lilac,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        [
                          Icons.menu_book_outlined,
                          Icons.edit_outlined,
                          Icons.bar_chart,
                        ][i],
                        color: AxiColors.primary,
                        size: 20,
                      ),
                    ),
                    Text(
                      ['Preparar', 'Registrar', 'Acompañar'][i],
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [
                        'Temario y próximas evaluaciones',
                        'Respuestas de las hojas impresas',
                        'Resultados e historial',
                      ][i],
                      style: const TextStyle(
                        color: AxiColors.muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ], gap: 7),
                ),
              ),
            ),
          ],
        ],
      ),
      const AxiTitle('Tus grupos', size: 23),
      AxiCard(
        child: spaced([
          Row(
            children: [
              const Expanded(child: AxiTitle('3.º A', size: 26)),
              AxiChip('${students.isEmpty ? 45 : students.length} alumnos'),
            ],
          ),
          const Text(
            '2026–2027 · Escuela Primaria Demo',
            style: TextStyle(color: AxiColors.muted),
          ),
          const Divider(),
          const Text(
            'Código para tus alumnos',
            style: TextStyle(color: AxiColors.muted),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  store.groupCode,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
      fontFamilyFallback: ['Atkinson'],
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: store.groupCode));
                  if (mounted) showMessage(context, 'Código copiado.');
                },
                child: const Text('Copiar'),
              ),
            ],
          ),
          AxiButton('Ver grupo', onPressed: () => go(1)),
        ]),
      ),
      InkWell(
        onTap: _createGroup,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFC3CCDD), width: 1.5),
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Column(
            children: [
              Text(
                '+',
                style: TextStyle(
                  fontFamily: 'Baloo2',
      fontFamilyFallback: ['Atkinson'],
                  fontSize: 30,
                  color: AxiColors.muted,
                ),
              ),
              Text(
                'Crear grupo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Text(
                'Grado, grupo y ciclo',
                style: TextStyle(color: AxiColors.muted),
              ),
            ],
          ),
        ),
      ),
      for (final g in (store.data['extraGroups'] as List? ?? []))
        AxiCard(
          child: Text(
            '${g['name']} · ${g['year']}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
    ]);
  }

  Widget _map() {
    if (!store.isDemo && !students.any((s) => _scoreOrNull(s, skill) != null)) {
      return spaced([
        const SectionHeader(
          'Mapa del grupo',
          subtitle: 'Solo evidencia sincronizada de la escuela.',
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final e in _skillNames.entries)
              AxiChip(
                e.value,
                selected: skill == e.key,
                onTap: () => setState(() => skill = e.key),
              ),
          ],
        ),
        const AxiCard(
          child: Text(
            'Todavía no hay diagnóstico descargado para esta habilidad. Los resultados aparecerán al sincronizar.',
          ),
        ),
        AxiButton('Sincronizar', onPressed: store.sync),
      ]);
    }
    final list = students;
    final average = list.isEmpty
        ? 0
        : list.map((s) => _score(s, skill)).reduce((a, b) => a + b) /
              list.length;
    final visible = list.where((s) => !only || _score(s, skill) < 50).toList();
    return spaced([
      const SectionHeader(
        'Mapa del grupo',
        subtitle: 'Cada avance cuenta. Sin comparaciones.',
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final e in _skillNames.entries) ...[
              AxiChip(
                e.value,
                selected: skill == e.key,
                onTap: () => setState(() => skill = e.key),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
      AxiCard(
        child: spaced([
          Text(
            _skillNames[skill]!,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          Row(
            children: [
              AxiTitle('${average.round()}%', size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${AxiColors.level(average)}\nDominio autónomo del grupo',
                  style: const TextStyle(color: AxiColors.muted, fontSize: 14),
                ),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Container(height: 12, color: AxiColors.levels[i]),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 7,
            children: [
              for (var i = 0; i < 4; i++)
                Text(
                  '${['Necesita apoyo', 'En proceso', 'Logrado', 'Dominado'][i]}: ${list.where((s) {
                    final p = _score(s, skill);
                    return p >= i * 25 && (i == 3 ? p <= 100 : p < (i + 1) * 25);
                  }).length}',
                  style: const TextStyle(color: AxiColors.muted, fontSize: 12),
                ),
            ],
          ),
        ]),
      ),
      AxiCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Solo quienes necesitan apoyo',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          value: only,
          onChanged: (v) => setState(() => only = v),
        ),
      ),
      for (final st in visible)
        InkWell(
          onTap: () => _openProfile(st),
          borderRadius: BorderRadius.circular(16),
          child: AxiCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                AvatarBadge(
                  initialsOf(_name(st)),
                  color: [
                    AxiColors.coral,
                    AxiColors.yellow,
                    AxiColors.teal,
                    AxiColors.lilac,
                  ][list.indexOf(st) % 4],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name(st),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_score(st, skill).round()}% · ${AxiColors.level(_score(st, skill))}',
                        style: const TextStyle(
                          color: AxiColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AxiColors.muted),
              ],
            ),
          ),
        ),
      if (visible.isEmpty)
        const Text(
          'Aún no hay resultados en este filtro.',
          style: TextStyle(color: AxiColors.muted),
        ),
    ]);
  }

  Widget _profile() {
    if (!store.isDemo) {
      final st = profile!;
      final detail = loadedProfile ?? <String, dynamic>{};
      final skills = AxiStore.maps(detail['skills']);
      final history = AxiStore.maps(detail['history']);
      return spaced([
        TextButton.icon(
          onPressed: () => setState(() => profile = null),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Mapa del grupo'),
        ),
        AxiCard(
          child: Row(
            children: [
              AvatarBadge(initialsOf(_name(st)), size: 58),
              const SizedBox(width: 12),
              Expanded(child: AxiTitle(_name(st), size: 25)),
            ],
          ),
        ),
        if (profileLoading) const LinearProgressIndicator(),
        if (profileError != null)
          AxiCard(
            child: Text(
              profileError!,
              style: const TextStyle(color: AxiColors.muted),
            ),
          ),
        for (final metric in skills)
          AxiCard(
            child: spaced([
              if (metric['masteryPercentage'] is num)
                SkillBar(
                  '${metric['name'] ?? 'Habilidad'}',
                  metric['masteryPercentage'] as num,
                )
              else
                Text(
                  '${metric['name'] ?? 'Habilidad'} · Sin evaluar',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              if (metric['autonomousPercentage'] is num)
                Text(
                  'Autónomo: ${_fmtValue(metric['autonomousPercentage'])}%',
                  style: const TextStyle(color: AxiColors.muted, fontSize: 13),
                ),
              if (metric['supportedPercentage'] is num)
                Text(
                  'Logrado con apoyo: ${_fmtValue(metric['supportedPercentage'])}%',
                  style: const TextStyle(color: AxiColors.muted, fontSize: 13),
                ),
            ]),
          ),
        const AxiTitle('Su camino de aprendizaje', size: 23),
        for (final cut in history)
          AxiCard(
            child: spaced([
              Text(
                '${cut['skillName'] ?? 'Habilidad'} · ${cut['grade'] ?? ''}.º',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              Text(
                '${cut['schoolYear'] ?? ''} · ${'${cut['recordedAt'] ?? ''}'.split('T').first}',
                style: const TextStyle(color: AxiColors.muted, fontSize: 12),
              ),
              if (cut['masteryPercentage'] is num)
                SkillBar('Dominio', cut['masteryPercentage'] as num),
              Text(
                'Autónomo: ${_fmtValue(cut['autonomousPercentage'])}% · Con apoyo: ${_fmtValue(cut['supportedPercentage'])}%',
                style: const TextStyle(color: AxiColors.muted, fontSize: 13),
              ),
            ]),
          ),
        if (!profileLoading && history.isEmpty)
          const AxiCard(
            child: Text(
              'Aún no hay cortes de historial descargados para este alumno. No se infieren resultados de grados anteriores.',
            ),
          ),
        if (detail['recommendedActivity'] is Map)
          AxiCard(
            color: AxiColors.lilac,
            child: spaced([
              const AxiTitle('Siguiente paso', size: 22),
              Text(
                '${detail['recommendedActivity']['title'] ?? detail['recommendedActivity']['name'] ?? 'Actividad sugerida'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${detail['recommendedActivity']['description'] ?? ''}',
                style: const TextStyle(color: AxiColors.muted, height: 1.4),
              ),
            ]),
          ),
      ]);
    }
    final st = profile!;
    return spaced([
      TextButton.icon(
        onPressed: () => setState(() => profile = null),
        icon: const Icon(Icons.arrow_back, size: 18),
        label: const Text('Mapa del grupo'),
      ),
      AxiCard(
        child: spaced([
          Row(
            children: [
              AvatarBadge(initialsOf(_name(st)), size: 58),
              const SizedBox(width: 12),
              Expanded(child: AxiTitle(_name(st), size: 25)),
            ],
          ),
          const Text(
            '3.º A · Historial entre grados',
            style: TextStyle(color: AxiColors.muted),
          ),
          for (final e in _skillNames.entries) ...[
            const Divider(),
            SkillBar(e.value, _score(st, e.key)),
          ],
          const Divider(),
          const Text(
            'Logrado con apoyo se registra aparte del dominio autónomo.',
            style: TextStyle(color: AxiColors.muted, fontSize: 13),
          ),
        ]),
      ),
      AxiCard(
        child: spaced([
          const AxiTitle('Su camino de aprendizaje', size: 22),
          for (final e in _skillNames.entries) ...[
            Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${(_score(st, e.key) - (2 - i) * 11).clamp(0, 100).round()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 38,
                          height:
                              (((_score(st, e.key) - (2 - i) * 11).clamp(
                                            0,
                                            100,
                                          )) *
                                          0.7 +
                                      10)
                                  .toDouble(),
                          decoration: BoxDecoration(
                            color: i == 2 ? AxiColors.primary : AxiColors.lilac,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${i + 1}.º',
                          style: const TextStyle(color: AxiColors.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          const Text(
            'Historial ilustrativo del diseño. Los datos reales se muestran al sincronizar la escuela.',
            style: TextStyle(color: AxiColors.muted, fontSize: 12),
          ),
        ]),
      ),
    ]);
  }

  Widget _curriculum() {
    if (!store.isDemo) return _liveCurriculum();
    final s = statuses;
    final seen = s.where((x) => x == 'seen').length;
    return spaced([
      const SectionHeader(
        'Temario',
        subtitle: 'Prepara el siguiente descubrimiento.',
      ),
      AxiCard(
        child: spaced([
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Cobertura del grupo',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${(seen / 6 * 100).round()}%',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: seen / 6,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: AxiColors.primary,
            backgroundColor: AxiColors.bg,
          ),
          Text(
            '$seen de 6 contenidos vistos',
            style: const TextStyle(color: AxiColors.muted),
          ),
        ]),
      ),
      for (var i = 0; i < _contents.length; i++)
        AxiCard(
          child: spaced([
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _contents[i][0],
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _contents[i][1],
                        style: const TextStyle(
                          color: AxiColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    final next = [...s];
                    next[i] = {
                      'pending': 'progress',
                      'progress': 'seen',
                      'seen': 'pending',
                    }[s[i]]!;
                    store.setValue('curriculumStatus', next);
                  },
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: s[i] == 'seen'
                          ? AxiColors.teal
                          : s[i] == 'progress'
                          ? AxiColors.cream
                          : AxiColors.bg,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      s[i] == 'seen'
                          ? 'Visto'
                          : s[i] == 'progress'
                          ? 'En curso'
                          : 'Sin ver',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            OutlinedButton(
              onPressed: () => _assign(_contents[i][0]),
              child: const Text('Asignar prueba'),
            ),
          ]),
        ),
    ]);
  }

  Widget _paper() {
    if (!store.isDemo) return _livePaper();
    final count =
        (store.data['paperCaptured'] as num?)?.toInt() ??
        (store.isDemo ? 12 : 0);
    return spaced([
      const SectionHeader('Papel', subtitle: 'Tus pruebas del grupo.'),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Column(
                children: [
                  Icon(
                    [
                      Icons.description_outlined,
                      Icons.edit_note_outlined,
                      Icons.camera_alt_outlined,
                    ][i],
                    size: 26,
                    color: AxiColors.ink,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    ['Imprime', 'Responden en papel', 'Captura o escanea'][i],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      AxiCard(
        child: spaced([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Fracciones · prueba 1',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AxiColors.cream,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'En\npapel',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          Text(
            '$count de 45 hojas',
            style: const TextStyle(color: AxiColors.muted, fontSize: 13),
          ),
          LinearProgressIndicator(
            value: count / 45,
            minHeight: 8,
            color: AxiColors.primary,
            backgroundColor: AxiColors.bg,
            borderRadius: BorderRadius.circular(8),
          ),
          Row(
            children: [
              Expanded(
                child: AxiButton(
                  'Hoja (PDF)',
                  secondary: true,
                  icon: Icons.description_outlined,
                  onPressed: () => _pdf(false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AxiButton(
                  'Tarjetas de pistas',
                  secondary: true,
                  onPressed: () => _pdf(true),
                ),
              ),
            ],
          ),
          AxiButton('Capturar hojas', onPressed: _beginCapture),
          AxiButton(
            'Escanear hoja',
            secondary: true,
            icon: Icons.document_scanner_outlined,
            onPressed: widget.onScan,
          ),
          const Text(
            'Los alumnos tienen la pantalla bloqueada para esta prueba mientras se aplica en papel.',
            style: TextStyle(color: AxiColors.muted, fontSize: 13, height: 1.4),
          ),
        ]),
      ),
      AxiCard(
        child: spaced([
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Valor posicional · prueba',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              AxiChip('Completa'),
            ],
          ),
          const Text(
            '45 de 45 hojas capturadas',
            style: TextStyle(color: AxiColors.muted),
          ),
        ]),
      ),
      if (store.scans.isNotEmpty) ...[
        const AxiTitle('Hojas guardadas', size: 22),
        for (final scan in store.scans)
          AxiCard(
            child: Row(
              children: [
                const Icon(
                  Icons.document_scanner_outlined,
                  color: AxiColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${scan['title'] ?? 'Hoja escaneada'}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${scan['status'] ?? 'Pendiente de conexión'}',
                        style: const TextStyle(
                          color: AxiColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: widget.onScan,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
      ],
    ]);
  }

  Widget _capture() {
    final st = students.isEmpty
        ? <String, dynamic>{'id': 1, 'name': 'Sofía Hernández'}
        : students[captureIndex % students.length];
    return spaced([
      TextButton.icon(
        onPressed: () => setState(() => capture = false),
        icon: const Icon(Icons.arrow_back, size: 18),
        label: const Text('Papel'),
      ),
      const SectionHeader('Captura rápida', subtitle: 'Fracciones · prueba 1'),
      Text(
        'Alumno ${captureIndex + 1} de ${students.isEmpty ? 45 : students.length}',
        style: const TextStyle(color: AxiColors.muted),
      ),
      AxiCard(
        child: spaced([
          Row(
            children: [
              AvatarBadge(initialsOf(_name(st)), size: 50),
              const SizedBox(width: 12),
              Expanded(child: AxiTitle(_name(st), size: 22)),
            ],
          ),
          for (var q = 0; q < _captureQuestionCount; q++)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reactivo ${q + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    for (final letter in ['A', 'B', 'C', 'D']) ...[
                      if (letter != 'A') const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: answers[q] == letter
                                ? AxiColors.primary
                                : Colors.white,
                            foregroundColor: answers[q] == letter
                                ? Colors.white
                                : AxiColors.ink,
                            minimumSize: const Size(44, 48),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => setState(() => answers[q] = letter),
                          child: Text(
                            letter,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: support,
            onChanged: (v) => setState(() => support = v ?? false),
            title: const Text(
              'Usó tarjetas de pistas',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: const Text(
              'Los aciertos se registrarán como Logrado con apoyo.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          AxiButton(
            saving ? 'Guardando…' : 'Guardar y siguiente',
            onPressed: saving ? null : () => _saveCapture(st),
          ),
          AxiButton(
            'Dejar pendiente',
            secondary: true,
            onPressed: () => setState(() {
              captureIndex++;
              answers = {};
              support = false;
            }),
          ),
        ]),
      ),
    ]);
  }

  Widget _more() {
    if (!store.isDemo) return _liveMore();
    return spaced([
      const SectionHeader(
        'Más para acompañar',
        subtitle: 'Aprendemos mejor en equipo.',
      ),
      AxiCard(
        child: spaced([
          const AxiTitle(teamLearningName, size: 25),
          const Text(
            'Multiplicación · 1 guía + hasta 2 compañeros',
            style: TextStyle(color: AxiColors.muted),
          ),
          for (final team in [
            ['Mesa 1', 'Ximena F.', 'Diego L. · Emiliano C.'],
            ['Mesa 2', 'Valentina G.', 'Leonardo R. · Mateo R.'],
            ['Mesa 3', 'Sofía H.', 'Santiago M.'],
          ])
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AxiColors.bg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: spaced([
                Text(
                  team[0],
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'Guía: ${team[1]}',
                  style: const TextStyle(
                    color: AxiColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(team[2]),
              ], gap: 5),
            ),
          const Text(
            'Mesa docente · Atención cercana para quienes requieren más acompañamiento.',
            style: TextStyle(color: AxiColors.muted, height: 1.4),
          ),
          AxiButton(
            store.data['teamsSaved'] == true
                ? '✓ Equipos guardados'
                : 'Guardar equipos',
            onPressed: () => store.setValue('teamsSaved', true),
          ),
          AxiButton(
            'Ver material para las mesas',
            secondary: true,
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: spaced([
                    const AxiTitle('Grupos iguales', size: 26),
                    const Text('Material de apoyo · Por validar con docente'),
                    const Text(
                      '1. Formen grupos con fichas.\n2. Cuenten cuántas fichas hay en cada grupo.\n3. Expliquen cómo lo representaron.\n\nLa persona guía hace preguntas y escucha; no entrega la respuesta.',
                      style: TextStyle(fontSize: 17, height: 1.6),
                    ),
                    AxiButton(
                      'Volver',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
      const AxiTitle('Tus cuestionarios', size: 23),
      for (final quiz in store.assignments)
        AxiCard(
          child: spaced([
            Text(
              '${quiz['title'] ?? 'Cuestionario'}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            Text(
              '${quiz['modality'] == 'paper' ? 'En papel' : 'En pantalla'} · ${quiz['questionCount'] ?? 4} preguntas',
              style: const TextStyle(color: AxiColors.muted),
            ),
            AxiButton(
              'Asignar al grupo',
              secondary: true,
              onPressed: () => _assign('${quiz['title'] ?? 'Cuestionario'}'),
            ),
          ]),
        ),
      AxiButton('Crear cuestionario', icon: Icons.add, onPressed: _createQuiz),
    ]);
  }

  Widget _liveHome() => spaced([
    SectionHeader(
      'Hola, ${firstName(store.teacherName)}',
      subtitle: 'Tu escuela, también sin conexión.',
    ),
    AxiCard(
      child: spaced([
        const AxiTitle('Un siguiente paso para cada alumno', size: 24),
        const Text(
          'Los grupos y actividades descargados permanecen disponibles en este teléfono.',
          style: TextStyle(color: AxiColors.muted, height: 1.4),
        ),
        AxiButton('Sincronizar con la escuela', onPressed: store.sync),
      ]),
    ),
    const AxiTitle('Tus grupos', size: 23),
    for (final group in AxiStore.maps(store.data['groups']))
      AxiCard(
        child: spaced([
          AxiTitle(
            '${group['grade'] ?? ''}.º ${group['section'] ?? ''}',
            size: 26,
          ),
          Text(
            '${group['schoolYear'] ?? ''}',
            style: const TextStyle(color: AxiColors.muted),
          ),
          Text(
            '${group['joinCode'] ?? store.groupCode}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 24,
              letterSpacing: 2,
            ),
          ),
          AxiButton('Ver mapa del grupo', onPressed: () => go(1)),
        ]),
      ),
    if (AxiStore.maps(store.data['groups']).isEmpty)
      const AxiCard(
        child: Text(
          'Todavía no hay grupos descargados. Conéctate a la red de la escuela y sincroniza.',
        ),
      ),
    AxiButton('Registrar hojas', secondary: true, onPressed: () => go(3)),
    AxiButton(
      'Crear grupo',
      secondary: true,
      icon: Icons.add,
      onPressed: _createGroup,
    ),
  ]);
  Widget _liveMore() => spaced([
    const SectionHeader(
      teamLearningName,
      subtitle: 'Solo información de tu grupo.',
    ),
    const AxiCard(
      child: Text(
        'Para preparar equipos, revisa la evidencia del mapa. La persona guía acompaña y hace preguntas; no responde por sus compañeros.',
        style: TextStyle(height: 1.5),
      ),
    ),
    const AxiTitle('Tus cuestionarios', size: 23),
    for (final assignment in store.assignments)
      AxiCard(
        child: spaced([
          Text(
            '${assignment['title'] ?? 'Cuestionario'}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          Text(
            assignment['modality'] == 'paper' ? 'En papel' : 'En pantalla',
            style: const TextStyle(color: AxiColors.muted),
          ),
          AxiButton(
            'Asignar al grupo',
            secondary: true,
            onPressed: () =>
                _assign('${assignment['title'] ?? 'Cuestionario'}'),
          ),
        ]),
      ),
    AxiButton('Crear cuestionario', icon: Icons.add, onPressed: _createQuiz),
  ]);
  Widget _livePaper() => spaced([
    const SectionHeader(
      'Papel',
      subtitle: 'Hojas impresas, con o sin internet.',
    ),
    for (final assignment in store.assignments.where(
      (a) => a['modality'] == 'paper',
    ))
      AxiCard(
        child: spaced([
          AxiTitle('${assignment['title'] ?? 'Evaluación en papel'}', size: 23),
          const Text(
            'Pantalla bloqueada para esta prueba.',
            style: TextStyle(color: AxiColors.muted, fontSize: 13),
          ),
          Row(
            children: [
              Expanded(
                child: AxiButton(
                  'Hoja PDF',
                  secondary: true,
                  onPressed: () => _downloadFor(assignment, false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AxiButton(
                  'Pistas',
                  secondary: true,
                  onPressed: () => _downloadFor(assignment, true),
                ),
              ),
            ],
          ),
          AxiButton(
            'Capturar hojas',
            onPressed: () async {
              await store.setValue('captureAssignmentId', assignment['id']);
              await _beginCapture();
            },
          ),
        ]),
      ),
    AxiButton(
      'Escanear hoja',
      icon: Icons.document_scanner_outlined,
      onPressed: widget.onScan,
    ),
    for (final scan in store.scans)
      AxiCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${scan['title'] ?? 'Hoja escaneada'}'),
          subtitle: Text('${scan['status'] ?? 'Pendiente de conexión'}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: widget.onScan,
        ),
      ),
    if (!store.assignments.any((a) => a['modality'] == 'paper'))
      const AxiCard(
        child: Text(
          'No hay pruebas en papel descargadas. Asígnalas desde Temario y sincroniza antes de salir de la escuela.',
        ),
      ),
  ]);
  Widget _liveCurriculum() {
    final raw = store.data['curriculum'];
    final contents = AxiStore.maps(raw is Map ? raw['contents'] : raw);
    final overrides = Map<String, dynamic>.from(
      store.data['curriculumOverrides'] as Map? ?? {},
    );
    return spaced([
      const SectionHeader(
        'Temario',
        subtitle: 'Avance guardado en este teléfono.',
      ),
      for (final item in contents)
        AxiCard(
          child: spaced([
            Text(
              '${item['title'] ?? item['content'] ?? item['name'] ?? 'Contenido'}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            Text(
              '${item['skillName'] ?? item['formativeField'] ?? ''}',
              style: const TextStyle(color: AxiColors.muted, fontSize: 13),
            ),
            AxiChip(
              '${overrides['${item['id']}'] ?? item['status'] ?? 'pending'}',
              onTap: () {
                final key = '${item['id']}';
                final old = overrides[key] ?? item['status'] ?? 'pending';
                overrides[key] =
                    {
                      'pending': 'in_progress',
                      'in_progress': 'seen',
                      'seen': 'pending',
                    }[old] ??
                    'pending';
                store.setValue('curriculumOverrides', overrides);
              },
            ),
            AxiButton(
              'Asignar prueba',
              secondary: true,
              onPressed: () =>
                  _assign('${item['title'] ?? item['name'] ?? 'Práctica'}'),
            ),
          ]),
        ),
      if (contents.isEmpty)
        const AxiCard(
          child: Text(
            'El temario aparecer? al descargar los datos de tu grupo.',
          ),
        ),
    ]);
  }

  Future<void> _downloadFor(Map<String, dynamic> assignment, bool hints) async {
    try {
      await store.downloadPaperPdf(assignment['id'], hints);
    } catch (error) {
      if (mounted) showMessage(context, '$error');
    }
  }

  int get _captureQuestionCount {
    if (store.isDemo) return 4;
    final paper =
        store.assignments
            .where((a) => a['id'] == store.data['captureAssignmentId'])
            .firstOrNull ??
        store.assignments.where((a) => a['modality'] == 'paper').firstOrNull;
    final questions = paper?['questions'];
    return questions is List
        ? questions.length
        : ((paper?['questionCount'] as num?)?.toInt() ?? 0);
  }

  Future<void> _beginCapture() async {
    try {
      final paper = store.assignments
          .where((a) => a['modality'] == 'paper')
          .firstOrNull;
      if (paper == null) {
        showMessage(context, 'Primero asigna una prueba en papel.');
        return;
      }
      if (!store.isDemo) await store.cachePaperAssignment(paper);
      if (mounted) setState(() => capture = true);
    } catch (error) {
      if (mounted) showMessage(context, '$error');
    }
  }

  Future<void> _saveCapture(Map<String, dynamic> st) async {
    setState(() => saving = true);
    try {
      await store.savePaperCapture(
        st['id'],
        List.generate(_captureQuestionCount, (i) => answers[i]),
        support,
      );
      await store.setValue(
        'paperCaptured',
        ((store.data['paperCaptured'] as num?) ?? (store.isDemo ? 12 : 0)) + 1,
      );
      if (mounted) {
        setState(() {
          captureIndex++;
          answers = {};
          support = false;
        });
      }
      if (mounted) showMessage(context, 'Hoja guardada en este teléfono.');
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          'No se pudo guardar. Tus selecciones siguen aquí.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _assign(String title) async {
    String modality = 'screen';
    bool all = true;
    final ids = <dynamic>{};
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AxiColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              22,
              22,
              22 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: spaced([
                const AxiTitle('Asignar prueba', size: 27),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const Text(
                  'Modalidad',
                  style: TextStyle(color: AxiColors.muted),
                ),
                Row(
                  children: [
                    Expanded(
                      child: AxiButton(
                        'Pantalla',
                        secondary: modality != 'screen',
                        onPressed: () => update(() => modality = 'screen'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AxiButton(
                        'Papel',
                        secondary: modality != 'paper',
                        onPressed: () => update(() => modality = 'paper'),
                      ),
                    ),
                  ],
                ),
                const Text(
                  'Destinatarios',
                  style: TextStyle(color: AxiColors.muted),
                ),
                RadioGroup<bool>(
                  groupValue: all,
                  onChanged: (value) => update(() => all = value ?? true),
                  child: const Column(
                    children: [
                      RadioListTile<bool>(
                        title: Text('Todo el grupo'),
                        value: true,
                      ),
                      RadioListTile<bool>(
                        title: Text('Algunos alumnos'),
                        value: false,
                      ),
                    ],
                  ),
                ),
                if (!all)
                  SizedBox(
                    height: 180,
                    child: ListView(
                      children: [
                        for (final st in students)
                          CheckboxListTile(
                            title: Text(_name(st)),
                            value: ids.contains(st['id']),
                            onChanged: (v) => update(() {
                              if (v == true) {
                                ids.add(st['id']);
                              } else {
                                ids.remove(st['id']);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                if (modality == 'paper')
                  const Text(
                    'Al asignar en papel, la prueba se bloqueará en la pantalla del alumno.',
                    style: TextStyle(color: AxiColors.muted, fontSize: 13),
                  ),
                AxiButton(
                  'Confirmar asignación',
                  onPressed: !all && ids.isEmpty
                      ? null
                      : () async {
                          try {
                            await store.createAssignment(
                              title,
                              modality,
                              all
                                  ? students.map((s) => s['id']).toList()
                                  : ids.toList(),
                            );
                            if (context.mounted) Navigator.pop(context);
                            if (mounted) {
                              showMessage(
                                this.context,
                                'Asignación guardada. ${modality == 'paper' ? 'Pantalla bloqueada para esta prueba.' : ''}',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              showMessage(
                                context,
                                'No se pudo guardar la asignación. Intenta de nuevo.',
                              );
                            }
                          }
                        },
                ),
                AxiButton(
                  'Cancelar',
                  secondary: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseGroup() async {
    await showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: spaced([
            const AxiTitle('Tu grupo', size: 24),
            ListTile(
              title: const Text('3.º A'),
              subtitle: const Text('2026–2027 · MAPA3A'),
              trailing: const Icon(
                Icons.check_circle,
                color: AxiColors.primary,
              ),
              onTap: () => Navigator.pop(context),
            ),
            for (final g in (store.data['extraGroups'] as List? ?? []))
              ListTile(
                title: Text('${g['name']}'),
                subtitle: Text('${g['year']}'),
                onTap: () {
                  Navigator.pop(context);
                  showMessage(
                    this.context,
                    'Grupo guardado localmente. Se vinculará al sincronizar.',
                  );
                },
              ),
          ]),
        ),
      ),
    );
  }

  String _fmtValue(dynamic value) =>
      value is num ? value.toStringAsFixed(value % 1 == 0 ? 0 : 1) : '—';
  Future<void> _openProfile(Map<String, dynamic> student) async {
    setState(() {
      profile = student;
      loadedProfile = null;
      profileLoading = !store.isDemo;
      profileError = null;
    });
    if (store.isDemo) return;
    try {
      final result = await store.loadStudentProfile(student['id']);
      if (mounted && profile?['id'] == student['id']) {
        setState(() => loadedProfile = result);
      }
    } catch (error) {
      if (mounted) setState(() => profileError = '$error');
    } finally {
      if (mounted) setState(() => profileLoading = false);
    }
  }

  Future<void> _createGroup() async {
    final name = TextEditingController(),
        year = TextEditingController(text: '2026–2027');
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const AxiTitle('Crear grupo', size: 24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Grado y grupo',
                hintText: '4.º B',
              ),
            ),
            TextField(
              controller: year,
              decoration: const InputDecoration(labelText: 'Ciclo escolar'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;
              try {
                if (store.isDemo) {
                  await store.setValue('extraGroups', [
                    ...(store.data['extraGroups'] as List? ?? []),
                    {'name': name.text.trim(), 'year': year.text.trim()},
                  ]);
                } else {
                  final match = RegExp(r'^([1-6])[^A-Za-z]*([A-Za-z]{1,5})$')
                      .firstMatch(name.text.trim());
                  if (match == null) {
                    showMessage(
                      context,
                      'Escribe el grado y grupo, por ejemplo 4.º B.',
                    );
                    return;
                  }
                  await store.createGroup(
                    int.parse(match.group(1)!),
                    match.group(2)!.toUpperCase(),
                    year.text.trim().replaceAll('–', '-'),
                  );
                }
                if (context.mounted) Navigator.pop(context);
              } catch (error) {
                if (context.mounted) showMessage(context, '$error');
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    name.dispose();
    year.dispose();
  }

  Future<void> _createQuiz() async {
    final name = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const AxiTitle('Crear cuestionario', size: 24),
        content: spaced([
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Nombre del cuestionario',
            ),
          ),
          const Text(
            'Se preparará una práctica de multiplicación de 4 reactivos. Mínimo 3 reactivos por habilidad.',
            style: TextStyle(color: AxiColors.muted, fontSize: 14),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;
              await store.createAssignment(name.text.trim(), 'screen', []);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    name.dispose();
  }

  Future<void> _pdf(bool hints) async {
    final paper =
        store.assignments
            .where((a) => a['id'] == store.data['captureAssignmentId'])
            .firstOrNull ??
        store.assignments.where((a) => a['modality'] == 'paper').firstOrNull;
    if (paper == null) {
      showMessage(context, 'Selecciona una prueba en papel.');
      return;
    }
    try {
      await store.downloadPaperPdf(paper['id'], hints);
    } catch (error) {
      if (mounted) showMessage(context, '$error');
    }
  }
}


/// Primer nombre sin tratamiento ("Mtra. Elena Torres" → "Elena").
String firstName(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  final name = words.firstWhere(
    (w) => !RegExp(r'^(mtr[oa]|prof[a]?|lic|dr[a]?|maestr[oa])\.?$', caseSensitive: false).hasMatch(w),
    orElse: () => words.first,
  );
  return name;
}
