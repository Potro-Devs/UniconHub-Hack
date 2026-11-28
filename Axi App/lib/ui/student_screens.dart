import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/brand.dart';
import '../data/axi_store.dart';
import '../widgets/mascot.dart';
import '../widgets/question_visual.dart';
import 'student_content.dart';

const _purple = Color(0xFF4D43AD);
const _shadow = Color(0xFF332B82);
const _lilac = Color(0xFFECE8FF);
const _ink = Color(0xFF18203A);
const _muted = Color(0xFF4A5573);
const _border = Color(0xFFD9D7E7);
const _teal = Color(0xFFD0F0E8);
const _yellow = Color(0xFFFFE49A);
const _cream = Color(0xFFFFF1CC);
const _coral = Color(0xFFFAAD9D);

/// Student-only routes contain no teacher controls, keys or group-wide history.
class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key, required this.store});
  final AxiStore store;
  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  AxiStore get store => widget.store;
  final _code = TextEditingController();
  final _scroll = ScrollController();
  final _speech = FlutterTts();
  int _tab = 0;
  String _view = '';
  String _stage = 'code';
  String? _error;
  bool _busy = false;
  Map<String, dynamic>? _selected;
  Map<String, dynamic> _selection = {};
  final List<String> _secret = [];
  List<String>? _firstSecret;
  int _lesson = 0, _step = 0, _question = 0, _game = 0, _round = 0;
  List<bool> _cells = [];
  List<int> _counts = [];
  String? _feedback;
  bool _gameHint = false, _gameDone = false;
  int _mascotMood = 0;
  Map<String, dynamic>? _activity;
  List<Map<String, dynamic>> _questions = [];
  int? _option;
  int _hint = 0;
  String get _color => '${store.data['mascotColor'] ?? 'rosa'}';
  bool get _joined => store.data['studentJoined'] == true;
  String get _firstName => store.studentName.trim().split(' ').first;
  bool get _done =>
      store.data['studentActivityDone'] == true &&
      !store.assignments.any((a) => a['demo'] != true && _isPending(a));
  bool _isPending(Map<String, dynamic> assignment) =>
      assignment['modality'] == 'screen' &&
      ![
        'completed',
        'completed_screen',
        'completed_paper',
        'closed',
      ].contains(assignment['status']) &&
      !(store.data['completedActivities'] as List? ?? []).contains(
        assignment['id'],
      );
  Map<String, dynamic> get _savedAnswers => Map<String, dynamic>.from(
    (store.data['studentAnswerDrafts'] as Map?) ?? {},
  );

  @override
  void dispose() {
    unawaited(_speech.stop().catchError((_) => 0));
    _code.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _go(String view, {int? tab}) {
    unawaited(_speech.stop().catchError((_) => 0));
    setState(() {
      _view = view;
      if (tab != null) _tab = tab;
      _error = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiFailure ? error.message : 'No pudimos completar ese paso. Tus datos guardados siguen en este teléfono. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enter() => _run(() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(
        () => _error =
            'Tu código tiene 6 letras y números. Revísalo con tu docente.',
      );
      return;
    }
    final result = await store.joinGroup(code);
    if (result == false) {
      setState(
        () => _error = 'Ese código no lo encontramos. Revísalo con tu docente y vuelve a intentar.',
      );
      return;
    }
    if (mounted) setState(() => _stage = 'name');
  });

  Future<void> _select(Map<String, dynamic> student) => _run(() async {
    final selection = await store.selectStudent(student);
    if (!mounted) return;
    if (selection['step'] == 'signed_in') return;
    setState(() {
      _selected = student;
      _selection = Map<String, dynamic>.from(selection);
      _secret.clear();
      _firstSecret = null;
      _stage = 'secret';
    });
  });

  Future<void> _pickSecret(String code) => _run(() async {
    final count = (_selection['imageCount'] as num?)?.toInt() ?? 2;
    setState(() => _secret.add(code));
    if (_secret.length < count) return;
    if (_selection['step'] == 'setup' && _firstSecret == null) {
      setState(() {
        _firstSecret = List.of(_secret);
        _secret.clear();
      });
      return;
    }
    if (_firstSecret != null && _secret.join('|') != _firstSecret!.join('|')) {
      setState(() {
        _error = 'Vamos a elegirla de nuevo, con calma.';
        _firstSecret = null;
        _secret.clear();
      });
      return;
    }
    final ok = await store.confirmStudentSecret(_selected!, List.of(_secret));
    if (mounted) {
      setState(() {
        _secret.clear();
        if (!ok) _error = 'No coincidió. Intenta con calma o pídele ayuda a tu maestra o maestro.';
      });
    }
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final focused = _view.isNotEmpty;
      return Scaffold(
        backgroundColor: const Color(0xFFF2F4FC),
        body: SafeArea(
          child: Column(
            children: [
              if (_joined) focused ? _focusHeader() : _header(),
              if (!store.online)
                Container(
                  width: double.infinity,
                  color: _cream,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  child: Text(
                    'Sin conexión · tus cambios están guardados${store.pendingCount > 0 ? ' · ${store.pendingCount} pendientes' : ''}',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: !_joined ? _onboarding() : _body(),
                ),
              ),
              if (_joined && !focused) _navigation(),
            ],
          ),
        ),
      );
    },
  );

  Widget _header() => Container(
    height: 66,
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        InkWell(
          onTap: () => _go('axi'),
          borderRadius: BorderRadius.circular(16),
          child: Row(
            children: [
              Mascot(size: 46, color: _color),
              const SizedBox(width: 8),
              _heading(appName, 26),
            ],
          ),
        ),
        const Spacer(),
        _pill(store.groupLabel, _lilac, _purple),
        const SizedBox(width: 10),
        PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'out') await store.logout();
            if (action == 'pack') await store.importLearningPack();
            if (action == 'export') await store.exportStudentResponses();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'pack',
              child: Text('Importar actividades del docente'),
            ),
            PopupMenuItem(
              value: 'export',
              child: Text('Compartir mis respuestas'),
            ),
            PopupMenuItem(value: 'out', child: Text('Cambiar de alumno')),
          ],
          child: CircleAvatar(
            radius: 19,
            backgroundColor: _lilac,
            child: Text(
              _initials(store.studentName),
              style: const TextStyle(
                color: _purple,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _focusHeader() {
    var title = 'Conoce a $appName';
    var sub = 'Tu ajolote guía';
    int count = 0, selected = 0;
    if (_view == 'lesson') {
      final l = studentLessons[_lesson];
      title = '${l['title']}';
      sub = 'Paso ${_step + 1} de ${(l['steps'] as List).length}';
      count = (l['steps'] as List).length;
      selected = _step;
    }
    if (_view == 'exercise') {
      title = '${_activity?['title'] ?? 'Multiplicación · práctica'}';
      sub = 'Un reactivo a la vez';
      count = _questions.length;
      selected = _question;
    }
    if (_view == 'game') {
      title = '${studentGames[_game]['title']}';
      sub = 'Reto ${_round + 1} de 3';
      count = 3;
      selected = _round;
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              _smallButton(Icons.close, 'Salir de la actividad', () => _go('')),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(title, 18),
                    Text(
                      sub,
                      style: const TextStyle(fontSize: 13, color: _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (count > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: List.generate(
                  count,
                  (i) => Expanded(
                    child: Container(
                      height: 8,
                      margin: EdgeInsets.only(right: i == count - 1 ? 0 : 5),
                      decoration: BoxDecoration(
                        color: i <= selected ? _purple : _lilac,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _navigation() {
    const labels = ['Inicio', 'Lecciones', 'Juegos', 'Progreso', 'Logros'];
    const icons = [
      Icons.home_outlined,
      Icons.menu_book_outlined,
      Icons.extension_outlined,
      Icons.flag_outlined,
      Icons.star_border_rounded,
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Row(
        children: List.generate(
          labels.length,
          (i) => Expanded(
            child: Semantics(
              selected: _tab == i,
              button: true,
              child: InkWell(
                onTap: () => _go('', tab: i),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 58),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: _tab == i ? _lilac : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icons[i],
                        size: 26,
                        color: _tab == i ? _purple : _muted,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _tab == i ? _purple : _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _onboarding() {
    if (_stage == 'name') return _nameStage();
    if (_stage == 'secret') return _secretStage();
    return Container(
      color: _lilac,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
      child: Column(
        children: [
          _steps(0),
          const SizedBox(height: 20),
          _mascotHalo(160),
          const SizedBox(height: 18),
          _heading(
            '¡Hola! ¿Cuál es el código de tu grupo?',
            30,
            align: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'Tu maestra o maestro te lo comparte. Tiene 6 letras y números.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, color: _muted, height: 1.45),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _code,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Baloo2',
      fontFamilyFallback: ['Atkinson'],
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: 7,
              color: _purple,
            ),
            decoration: InputDecoration(
              hintText: '······',
              counterText: '',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: const BorderSide(color: _border, width: 3),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onSubmitted: (_) => _enter(),
          ),
          const SizedBox(height: 16),
          _errorBox(),
          _button(
            _busy ? 'Buscando tu grupo…' : 'Entrar   ✦',
            _busy ? null : _enter,
          ),
          TextButton(
            onPressed: () {
              _code.text = 'MAPA3A';
              _enter();
            },
            child: const Text(
              'Usar el código de la demo · MAPA3A',
              textAlign: TextAlign.center,
            ),
          ),
          TextButton(
            onPressed: () => store.importLearningPack(),
            child: const Text('Importar actividades sin internet'),
          ),
          TextButton(
            onPressed: () => store.logout(),
            child: const Text('← Volver al acceso'),
          ),
        ],
      ),
    );
  }

  Widget _nameStage() => Container(
    color: _lilac,
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _steps(1),
        const SizedBox(height: 20),
        _card(
          Row(
            children: [
              Mascot(size: 76, color: _color, mood: 'acierto'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GRUPO ${store.groupLabel}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: _purple,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const Text(
                      '¡Te encontré! Ahora toca tu nombre.',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _heading('¿Cuál es tu nombre?', 30),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.35,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: store.students.map((s) {
            final name =
                '${s['displayName'] ?? s['name'] ?? s['firstNames'] ?? 'Alumno'}';
            return _tapCard(
              onTap: _busy ? null : () => _select(s),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    backgroundColor: _avatarColor(s),
                    child: Text(
                      '${s['initials'] ?? _initials(name)}',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  _heading(_shortName(name), 18, align: TextAlign.center),
                ],
              ),
            );
          }).toList(),
        ),
        _errorBox(),
        TextButton(
          onPressed: () => setState(() => _stage = 'code'),
          child: const Text('← Cambiar código'),
        ),
      ],
    ),
  );

  Widget _secretStage() {
    final name =
        '${_selected?['displayName'] ?? _selected?['name'] ?? 'tu nombre'}';
    final images =
        (_selection['images'] as List?) ??
        const [
          {'code': 'cat', 'label': 'Gato'},
          {'code': 'dog', 'label': 'Perro'},
          {'code': 'rabbit', 'label': 'Conejo'},
          {'code': 'bird', 'label': 'Pájaro'},
          {'code': 'fish', 'label': 'Pez'},
          {'code': 'turtle', 'label': 'Tortuga'},
          {'code': 'butterfly', 'label': 'Mariposa'},
          {'code': 'frog', 'label': 'Rana'},
          {'code': 'bear', 'label': 'Oso'},
        ];
    final count = (_selection['imageCount'] as num?)?.toInt() ?? 2;
    final ask = _selection['step'] == 'ask_teacher';
    return Container(
      color: _lilac,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _steps(2),
          const SizedBox(height: 22),
          _mascotHalo(110),
          const SizedBox(height: 18),
          _heading('¿Eres $name?', 30, align: TextAlign.center),
          const SizedBox(height: 14),
          Text(
            ask
                ? 'Todavía no tienes imagen secreta. Pídele ayuda a tu maestra o maestro para elegirla.'
                : _selection['step'] == 'setup'
                ? (_firstSecret == null
                      ? 'Elige ${count == 1 ? 'tu imagen secreta' : 'tus dos imágenes en orden'}.'
                      : 'Ahora vuelve a tocar ${count == 1 ? 'la misma imagen' : 'las mismas imágenes en orden'}.')
                : 'Toca ${count == 1 ? 'tu imagen secreta' : 'tus dos imágenes secretas, en orden'}.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, height: 1.4),
          ),
          const SizedBox(height: 16),
          _errorBox(),
          if (!ask) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                count,
                (i) => Container(
                  width: 44,
                  height: 44,
                  margin: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: i < _secret.length ? _purple : Colors.white,
                    border: Border.all(color: _border, width: 2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: images.map((raw) {
                final image = Map<String, dynamic>.from(raw as Map);
                final code = '${image['code']}';
                return _tapCard(
                  onTap: _busy ? null : () => _pickSecret(code),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_emoji(code), style: const TextStyle(fontSize: 32)),
                      Text(
                        '${image['label'] ?? code}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          TextButton(
            onPressed: () => setState(() => _stage = 'name'),
            child: const Text('← No soy yo'),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_view == 'lesson') return _lessonView();
    if (_view == 'exercise') return _exerciseView();
    if (_view == 'game') return _gameView();
    if (_view == 'axi') return _axiView();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_tab == 0) _home(),
          if (_tab == 1) _lessons(),
          if (_tab == 2) _games(),
          if (_tab == 3) _progress(),
          if (_tab == 4) _achievements(),
        ],
      ),
    );
  }

  Widget _home() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TU ESPACIO PARA DESCUBRIR',
                  style: TextStyle(
                    color: _purple,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                _heading('¡Hola, $_firstName!', 34),
                const Text(
                  'Hoy puedes aprender algo nuevo. A tu ritmo.',
                  style: TextStyle(color: _muted, fontSize: 16, height: 1.45),
                ),
              ],
            ),
          ),
          const Text(
            '✦',
            style: TextStyle(color: Color(0xFFF3AD30), fontSize: 52),
          ),
        ],
      ),
      const SizedBox(height: 22),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _mascotHalo(150)),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: _pill(
                _done ? '¡LO HICISTE!' : 'TU MISIÓN DE HOY',
                _purple,
                Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            _heading(
              _done ? 'Un paso más en tu camino' : 'Multiplicación · práctica',
              30,
            ),
            const SizedBox(height: 10),
            Text(
              _done ? 'Puedes seguir descubriendo con tus lecciones y juegos.' : 'Tu docente preparó una actividad para ti. Descubre los grupos iguales.',
              style: const TextStyle(fontSize: 17, height: 1.45),
            ),
            const SizedBox(height: 18),
            _button(
              _done ? 'Explorar juegos   ✦' : 'Continuar actividad   ✦',
              _done ? () => _go('', tab: 2) : _openExercise,
            ),
            const SizedBox(height: 12),
            const Text(
              'Sin prisa. Pedir ayuda también es aprender.',
              style: TextStyle(fontSize: 15, color: _muted),
            ),
          ],
        ),
        color: _lilac,
        border: const Color(0xFFD5D0F5),
        shadow: true,
        radius: 32,
      ),
      const SizedBox(height: 24),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _symbol('✿', _cream),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _heading('Mi camino de descubrimientos', 22),
                      const Text(
                        'Cada paso cuenta. A tu ritmo.',
                        style: TextStyle(color: _muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...List.generate(5, (i) {
              const titles = [
                'Valor posicional',
                'Leer y descubrir',
                'Multiplicación · práctica',
                'Fracciones · en papel',
                'Próximo descubrimiento',
              ];
              final completed =
                  i < 2 &&
                  (store.data['lessonsCompleted'] as List? ?? []).length > i;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: completed
                            ? _teal
                            : i == 2
                            ? _purple
                            : _lilac,
                        border: Border.all(
                          color: i == 2 ? _shadow : _border,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        completed
                            ? Icons.check
                            : i == 3
                            ? Icons.description_outlined
                            : i == 4
                            ? Icons.lock_outline
                            : Icons.star_border,
                        color: i == 2 ? Colors.white : _purple,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        titles[i],
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: i == 4 ? _muted : _ink,
                        ),
                      ),
                    ),
                    if (i == 2)
                      const Icon(Icons.arrow_forward_rounded, color: _purple),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
      const SizedBox(height: 20),
      _tapCard(
        onTap: () => _go('', tab: 2),
        color: _teal,
        child: Row(
          children: [
            _symbol('✦', Colors.white),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading('Aprende jugando', 23),
                  const Text(
                    'Pinta, reparte y construye.',
                    style: TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: _purple),
          ],
        ),
      ),
      const SizedBox(height: 22),
      _heading('En tu mochila', 24),
      const SizedBox(height: 12),
      _card(
        Column(
          children: [
            _backpackLine(
              Icons.check_circle_outline,
              '${(store.data['lessonsCompleted'] as List? ?? []).length} lecciones exploradas',
              _teal,
            ),
            _backpackLine(
              Icons.description_outlined,
              'Las pruebas en papel se responden con tu docente',
              _cream,
            ),
            _backpackLine(
              Icons.cloud_upload_outlined,
              '${store.pendingCount} cambios por sincronizar',
              _lilac,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _errorBox(),
    ],
  );

  Widget _lessons() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading('Mis lecciones', 32),
      const SizedBox(height: 6),
      const Text(
        'Mira, toca y descubre algo nuevo. Puedes volver cuando quieras.',
        style: TextStyle(fontSize: 16, color: _muted, height: 1.45),
      ),
      const SizedBox(height: 20),
      ...List.generate(studentLessons.length, (i) {
        final l = studentLessons[i];
        final completed = (store.data['lessonsCompleted'] as List? ?? [])
            .contains(i);
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _tapCard(
            onTap: () {
              setState(() {
                _lesson = i;
                _step = 0;
              });
              _go('lesson');
            },
            child: Row(
              children: [
                _symbol('${l['symbol']}', Color(l['color'] as int)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _heading('${l['title']}', 23),
                      Text(
                        '${l['sub']}',
                        style: const TextStyle(fontSize: 14, color: _muted),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        completed
                            ? '✓ Ya la exploraste'
                            : '${(l['steps'] as List).length} pasos · a tu ritmo',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _purple,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: _purple),
              ],
            ),
          ),
        );
      }),
      const Text(
        'Contenido de práctica incorporado · por validar con docente.',
        style: TextStyle(color: _muted, fontSize: 12),
      ),
    ],
  );

  Widget _lessonView() {
    final lesson = studentLessons[_lesson];
    final steps = List<Map<String, dynamic>>.from(lesson['steps'] as List);
    final step = steps[_step];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _card(
            Column(
              children: [
                _heading('${step['title']}', 29, align: TextAlign.center),
                const SizedBox(height: 24),
                _lessonArt(step),
                const SizedBox(height: 22),
                _card(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Mascot(size: 78, color: _color, mood: 'pista'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${step['text']}',
                          style: const TextStyle(fontSize: 18, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                  color: _cream,
                ),
              ],
            ),
            radius: 30,
            shadow: true,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              if (_step > 0) ...[
                Expanded(
                  child: _button(
                    'Atrás',
                    () => setState(() => _step--),
                    secondary: true,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _button(_step == steps.length - 1 ? '¡Lo entendí!' : 'Siguiente →', () async {
                  if (_step < steps.length - 1) {
                    setState(() => _step++);
                  } else {
                    final done = List<dynamic>.from(
                      store.data['lessonsCompleted'] as List? ?? [],
                    );
                    if (!done.contains(_lesson)) done.add(_lesson);
                    await store.setValue('lessonsCompleted', done);
                    if (mounted) {
                      _go('', tab: 1);
                      _celebrate(
                        '¡Un descubrimiento más!',
                        'Exploraste ${lesson['title']}. Puedes volver cuando quieras.',
                      );
                    }
                  }
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _lessonArt(Map<String, dynamic> s) {
    if (s['kind'] == 'fraction') {
      return Column(
        children: [
          _fractionTiles(s['parts'] as int, s['painted'] as int),
          if ((s['parts'] as int) > 1)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _fraction('${s['painted']}', '${s['parts']}'),
            ),
        ],
      );
    }
    if (s['kind'] == 'groups') {
      return Column(
        children: [
          _groups(s['groups'] as int, s['each'] as int),
          const SizedBox(height: 16),
          _heading('${s['equation']}', 30, align: TextAlign.center),
        ],
      );
    }
    if (s['kind'] == 'blocks') {
      return Column(
        children: [
          _heading('${s['number']}', 42),
          const SizedBox(height: 15),
          _blocks(List<int>.from(s['counts'] as List)),
        ],
      );
    }
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('El ajolote', 24),
          const SizedBox(height: 12),
          Text(
            'El ajolote es un anfibio que vive en los canales de Xochimilco. Sus branquias parecen pequeñas plumas. Necesita agua limpia para vivir.',
            style: TextStyle(
              fontSize: 21,
              height: 1.65,
              backgroundColor: s['mark'] == true ? _cream : Colors.transparent,
            ),
          ),
          const SizedBox(height: 14),
          Mascot(size: 110, color: _color),
        ],
      ),
      color: const Color(0xFFF7F8FE),
    );
  }

  Future<void> _openExercise() => _run(() async {
    Map<String, dynamic>? assignment;
    for (final a in store.assignments) {
      if (_isPending(a)) {
        assignment = a;
        break;
      }
    }
    List<Map<String, dynamic>> questions = [];
    if (assignment != null && assignment['demo'] != true) {
      questions = await store.openAssignment(assignment);
      if (questions.isEmpty) {
        if (mounted) {
          setState(
            () => _error = 'Esta actividad aún no está descargada. Conéctate para descargarla o explora las lecciones y juegos sin internet.',
          );
        }
        return;
      }
    } else {
      assignment = {
        'id': 'practice-multiplication',
        'title': 'Multiplicación · práctica',
        'localPractice': true,
      };
      questions = studentQuestions
          .map((q) => Map<String, dynamic>.from(q))
          .toList();
    }
    final drafts = _savedAnswers;
    final hintLevels = Map<String, dynamic>.from(
      store.data['studentHints'] as Map? ?? {},
    );
    for (var i = 0; i < questions.length; i++) {
      final key = '${assignment['id']}:$i';
      final q = questions[i];
      final used = (q['maxHintLevelUsed'] as num?)?.toInt() ?? 0;
      hintLevels[key] = math.max((hintLevels[key] as num?)?.toInt() ?? 0, used);
      if (q['answered'] == true && !drafts.containsKey(key)) {
        final options = q['options'] as List? ?? [];
        final selected = options.indexWhere(
          (o) => o is Map && o['id'] == q['selectedOptionId'],
        );
        drafts[key] = {
          'option': selected < 0 ? null : selected,
          'hintLevel': used,
        };
      }
    }
    await store.setValue('studentAnswerDrafts', drafts);
    await store.setValue('studentHints', hintLevels);
    if (mounted) {
      setState(() {
        _activity = assignment;
        _questions = questions;
        _question = 0;
        _hint = 0;
        _option = null;
      });
      _restoreQuestion();
      _go('exercise');
    }
  });

  void _restoreQuestion() {
    unawaited(_speech.stop().catchError((_) => 0));
    final key = '${_activity?['id']}:$_question';
    final saved = _savedAnswers[key];
    _option = saved is Map ? (saved['option'] as num?)?.toInt() : null;
    final hints = store.data['studentHints'] as Map? ?? {};
    final persisted = (hints[key] as num?)?.toInt() ?? 0;
    _hint = math.max(
      persisted,
      saved is Map ? (saved['hintLevel'] as num?)?.toInt() ?? 0 : 0,
    );
  }

  Widget _exerciseView() {
    if (_questions.isEmpty) return const SizedBox.shrink();
    final q = _questions[_question];
    final saved = _savedAnswers['${_activity?['id']}:$_question'];
    final options = List<dynamic>.from(q['options'] as List? ?? []);
    final hints = List<dynamic>.from(q['hints'] as List? ?? []);
    final answered = List.generate(
      _questions.length,
      (i) => _savedAnswers.containsKey('${_activity?['id']}:$i'),
    ).where((x) => x).length;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 8,
            children: List.generate(
              _questions.length,
              (i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Semantics(
                  label: 'Pregunta ${i + 1}',
                  selected: i == _question,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _question = i;
                        _restoreQuestion();
                      });
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _question ? _purple : Colors.white,
                        border: Border.all(color: _border, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _savedAnswers.containsKey('${_activity?['id']}:$i')
                            ? '✓'
                            : '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: i == _question ? Colors.white : _purple,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'PREGUNTA ${_question + 1}',
                  style: const TextStyle(
                    color: _purple,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                _heading('${q['prompt'] ?? q['stem'] ?? ''}', 25),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _speak(
                      '${q['prompt'] ?? q['stem'] ?? ''}. ${q['visual'] is Map ? describeQuestionVisual(Map<String, dynamic>.from(q['visual'])) : ''}',
                    ),
                    icon: const Icon(Icons.volume_up_outlined),
                    label: const Text('Escuchar'),
                  ),
                ),
                const SizedBox(height: 18),
                if (q['groups'] != null)
                  _groups(q['groups'] as int, q['each'] as int),
                if (q['visual'] is Map)
                  _visual(Map<String, dynamic>.from(q['visual'] as Map)),
                if (_hint > 0 && hints.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _card(
                      Text(
                        'Pista $_hint de 3\n${hints[math.min(_hint - 1, hints.length - 1)]}',
                        style: const TextStyle(fontSize: 17, height: 1.5),
                      ),
                      color: _cream,
                    ),
                  ),
                const SizedBox(height: 16),
                GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: 78,
                  ),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: options.length,
                  itemBuilder: (context, i) {
                    final raw = options[i];
                    final text = raw is Map
                        ? '${raw['text'] ?? raw['label']}'
                        : '$raw';
                    return _tapCard(
                      color: _option == i ? _lilac : Colors.white,
                      onTap: saved != null
                          ? null
                          : () => setState(() => _option = i),
                      child: Row(
                        children: [
                          Text(
                            _option == i ? '●' : String.fromCharCode(65 + i),
                            style: const TextStyle(
                              fontSize: 18,
                              color: _purple,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _heading(text, 21, align: TextAlign.center),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                if (saved != null)
                  _card(
                    const Text(
                      '✓ Respuesta guardada. Puedes ir a otra pregunta con los círculos de arriba.',
                      style: TextStyle(fontSize: 16),
                    ),
                    color: _teal,
                  )
                else
                  _button(
                    _busy ? 'Guardando…' : 'Guardar respuesta',
                    _option == null || _busy ? null : _saveAnswer,
                  ),
                TextButton(
                  onPressed: _hint >= 3 || saved != null || _busy
                      ? null
                      : _requestHint,
                  child: Text(
                    _hint >= 3
                        ? 'Ya exploraste las tres pistas'
                        : '💡 Necesito una pista (${_hint + 1}/3)',
                  ),
                ),
              ],
            ),
            radius: 30,
            shadow: true,
          ),
          const SizedBox(height: 16),
          _card(
            Row(
              children: [
                Mascot(
                  size: 82,
                  color: _color,
                  mood: _hint > 0 ? 'pista' : 'feliz',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _hint > 0
                        ? 'Tu pista está junto a la pregunta. Mírala con calma.'
                        : 'Lee con calma. Si te atoras, pídeme una pista.',
                    style: const TextStyle(fontSize: 17, height: 1.4),
                  ),
                ),
              ],
            ),
            color: _lilac,
          ),
          const SizedBox(height: 14),
          const Text(
            'Sin prisa: aquí no hay tiempo límite.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: _muted),
          ),
          if (answered > 0) ...[
            const SizedBox(height: 16),
            _card(
              Text(
                'Llevas $answered de ${_questions.length}. Si ya no quieres seguir, puedes terminar.',
                style: const TextStyle(fontSize: 16),
              ),
              color: answered == _questions.length ? _teal : Colors.white,
            ),
            const SizedBox(height: 12),
            _button('Terminar actividad', _finishActivity),
          ],
          _errorBox(),
        ],
      ),
    );
  }

  Future<void> _speak(String text) async {
    try {
      await _speech.stop();
      await _speech.setLanguage('es-MX');
      final result = await _speech.speak(text);
      if (result == 1 || !mounted) return;
    } catch (_) {
      if (!mounted) return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No hay una voz de español disponible. Puedes instalarla en los ajustes del teléfono y usarla sin internet.',
          ),
        ),
      );
    }
  }

  Future<void> _requestHint() => _run(() async {
    final question = _questions[_question];
    final texts = List<dynamic>.from(question['hints'] as List? ?? []);
    final next = _hint + 1;
    String text;
    if (_activity?['localPractice'] == true || texts.length >= next) {
      if (texts.length < next) throw StateError('Pista no descargada');
      text = '${texts[next - 1]}';
    } else {
      text = await store.requestStudentHint(
        _activity!['id'],
        _question + 1,
        next,
      );
    }
    while (texts.length < next) {
      texts.add('');
    }
    texts[next - 1] = text;
    final levels = Map<String, dynamic>.from(
      store.data['studentHints'] as Map? ?? {},
    );
    levels['${_activity?['id']}:$_question'] = next;
    await store.setValue('studentHints', levels);
    if (mounted) {
      setState(() {
        question['hints'] = texts;
        _hint = next;
      });
    }
  });

  Future<void> _saveAnswer() => _run(() async {
    if (_option == null) return;
    final values = _savedAnswers;
    values['${_activity?['id']}:$_question'] = {
      'option': _option,
      'hintLevel': _hint,
    };
    await store.setValue('studentAnswerDrafts', values);
    if (_activity?['localPractice'] != true) {
      final raw = (_questions[_question]['options'] as List)[_option!];
      final label = raw is Map
          ? '${raw['label']}'
          : String.fromCharCode(65 + _option!);
      await store.saveStudentAnswer(
        _activity!['id'],
        _question + 1,
        label,
        _hint,
      );
    }
    if (!mounted) return;
    final next = List.generate(
      _questions.length,
      (i) => i,
    ).where((i) => !values.containsKey('${_activity?['id']}:$i'));
    setState(() {
      if (next.isNotEmpty) _question = next.first;
      _restoreQuestion();
    });
  });

  Future<void> _finishActivity() => _run(() async {
    if (_activity?['localPractice'] != true) {
      await store.completeActivity(_activity!['id']);
    }
    await store.setValue('studentActivityDone', true);
    if (mounted) {
      _go('', tab: 0);
      _celebrate(
        '¡Terminaste ${_activity?['title']}!',
        'Probaste, pensaste y seguiste aprendiendo. ${store.online ? 'Tu avance está guardado.' : 'Tus respuestas están guardadas en este teléfono.'}',
      );
    }
  });

  Widget _games() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading('Aprende jugando', 32),
      const SizedBox(height: 7),
      const Text(
        'Prueba, mueve y descubre. Aquí puedes volver a intentarlo.',
        style: TextStyle(fontSize: 16, color: _muted, height: 1.45),
      ),
      const SizedBox(height: 20),
      ...List.generate(studentGames.length, (i) {
        final g = studentGames[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _tapCard(
            onTap: () => _openGame(i),
            child: Row(
              children: [
                _symbol('${g['symbol']}', Color(g['color'] as int), size: 70),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _heading('${g['title']}', 24),
                      Text(
                        '${g['description']}',
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '3 retos · sin prisa',
                        style: TextStyle(
                          color: _purple,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward, color: _purple),
              ],
            ),
          ),
        );
      }),
      _card(
        const Text(
          'Funcionan sin internet. Tus descubrimientos se guardan en este teléfono.',
          style: TextStyle(fontSize: 15, height: 1.4),
        ),
        color: _lilac,
      ),
    ],
  );

  void _openGame(int index) {
    setState(() {
      _game = index;
      _round = 0;
      _gameDone = false;
      _feedback = null;
      _gameHint = false;
      _resetRound();
    });
    final saved = store.data['studentGame'];
    if (saved is Map && saved['game'] == index && saved['done'] != true) {
      setState(() {
        _round = (saved['round'] as num?)?.toInt() ?? 0;
        _cells = List<bool>.from(saved['cells'] as List? ?? []);
        _counts = List<int>.from(saved['counts'] as List? ?? []);
      });
    }
    _go('game');
  }

  Map<String, dynamic> get _roundData => Map<String, dynamic>.from(
    (studentGames[_game]['rounds'] as List)[_round] as Map,
  );
  void _resetRound() {
    final r = _roundData;
    _cells = List.filled((r['parts'] as int?) ?? 0, false);
    _counts = List.filled(_game == 1 ? r['groups'] as int : 3, 0);
    _feedback = null;
    _gameHint = false;
  }

  void _persistGame() => store.setValue('studentGame', {
    'game': _game,
    'round': _round,
    'cells': _cells,
    'counts': _counts,
    'done': _gameDone,
  });

  Widget _gameView() {
    final g = studentGames[_game], r = _roundData;
    if (_gameDone) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: _card(
          Column(
            children: [
              Mascot(size: 150, color: _color, mood: 'celebra'),
              const SizedBox(height: 16),
              _heading(
                '¡Completaste los 3 retos!',
                32,
                align: TextAlign.center,
              ),
              const SizedBox(height: 14),
              const Text(
                'Probaste, ajustaste y lo descubriste. Puedes jugar otra vez cuando quieras.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, height: 1.5),
              ),
              const SizedBox(height: 22),
              _button('Jugar otra vez', () {
                setState(() {
                  _round = 0;
                  _gameDone = false;
                  _resetRound();
                });
                _persistGame();
              }),
              const SizedBox(height: 12),
              _button('Otros juegos', () => _go('', tab: 2), secondary: true),
            ],
          ),
          color: _lilac,
          radius: 30,
        ),
      );
    }
    String title, instruction, hint;
    if (_game == 0) {
      title = 'Pinta ${r['target']} de ${r['parts']} partes';
      instruction = 'Toca partes del mismo tamaño para formar la fracción.';
      hint = 'Mira el número de arriba: indica cuántas partes debes pintar.';
    } else if (_game == 1) {
      title = '${r['groups']} grupos de ${r['each']}';
      instruction =
          'Reparte ${r['groups'] * r['each']} fichas para que cada canasta tenga la misma cantidad.';
      hint = 'Cada canasta representa un grupo. Compara sus cantidades.';
    } else {
      title = 'Construye el número';
      instruction =
          'Usa centenas, decenas y unidades para representar ${r['number']}.';
      hint = 'La primera cifra indica centenas, la segunda decenas y la última unidades.';
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${g['verb']}'.toUpperCase(),
              style: const TextStyle(
                fontSize: 13,
                color: _purple,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 5),
            _heading(title, 28),
            const SizedBox(height: 8),
            Text(
              instruction,
              style: const TextStyle(color: _muted, fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 18),
            _card(
              _game == 0
                  ? Column(
                      children: [
                        _fraction('${r['target']}', '${r['parts']}'),
                        const SizedBox(height: 20),
                        _fractionTiles(
                          r['parts'] as int,
                          0,
                          cells: _cells,
                          onTap: (i) {
                            setState(() {
                              _cells[i] = !_cells[i];
                              _feedback = null;
                            });
                            _persistGame();
                          },
                        ),
                      ],
                    )
                  : _game == 1
                  ? _baskets(r)
                  : Column(
                      children: [
                        const Text(
                          'Construye',
                          style: TextStyle(fontSize: 14, color: _muted),
                        ),
                        _heading('${r['number']}', 48),
                        const SizedBox(height: 18),
                        _placeControls(),
                      ],
                    ),
              color: const Color(0xFFF7F8FE),
            ),
            if (_gameHint)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _card(
                  Text(
                    '💡 $hint',
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                  color: _cream,
                ),
              ),
            if (_feedback != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _card(
                  Row(
                    children: [
                      Mascot(
                        size: 64,
                        color: _color,
                        mood: _feedback == 'ok' ? 'acierto' : 'calma',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _heading(
                              _feedback == 'ok'
                                  ? '¡Lo descubriste!'
                                  : 'Casi lo tienes',
                              20,
                            ),
                            Text(
                              _feedback == 'ok'
                                  ? 'Comparaste, probaste y encontraste una forma de representarlo.'
                                  : 'Mira de nuevo los grupos o las partes. Puedes ajustar tu respuesta.',
                              style: const TextStyle(fontSize: 15, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  color: _feedback == 'ok' ? _teal : _cream,
                ),
              ),
            const SizedBox(height: 20),
            _button(
              _feedback == 'ok'
                  ? (_round == 2 ? '¡Terminar!' : 'Siguiente reto →')
                  : 'Comprobar',
              _feedback == 'ok' ? _nextRound : _checkGame,
            ),
            TextButton(
              onPressed: () => setState(() => _gameHint = !_gameHint),
              child: Text(_gameHint ? 'Ocultar pista' : 'Necesito una pista'),
            ),
          ],
        ),
        radius: 30,
        shadow: true,
      ),
    );
  }

  Widget _baskets(Map<String, dynamic> r) {
    final total = (r['groups'] as int) * (r['each'] as int);
    final used = _counts.fold(0, (a, b) => a + b);
    return Column(
      children: [
        _card(
          Row(
            children: [
              const Icon(Icons.circle, color: _purple),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${total - used} fichas por repartir',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          color: _teal,
        ),
        const SizedBox(height: 14),
        GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 186,
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _counts.length,
          itemBuilder: (context, i) => _card(
            Column(
              children: [
                _heading('Canasta ${i + 1}', 16),
                Expanded(
                  child: Center(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      alignment: WrapAlignment.center,
                      children: List.generate(
                        _counts[i],
                        (_) => Container(
                          width: 15,
                          height: 15,
                          decoration: const BoxDecoration(
                            color: _purple,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _counter(
                  _counts[i],
                  () => _changeCount(i, -1),
                  used < total ? () => _changeCount(i, 1) : null,
                ),
              ],
            ),
            padding: 10,
          ),
        ),
      ],
    );
  }

  Widget _placeControls() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: List.generate(
      3,
      (i) => Expanded(
        child: Padding(
          padding: EdgeInsets.only(right: i == 2 ? 0 : 7),
          child: _card(
            Column(
              children: [
                _heading(
                  ['Centenas', 'Decenas', 'Unidades'][i],
                  14,
                  align: TextAlign.center,
                ),
                SizedBox(
                  height: 112,
                  child: Center(child: _blockType(i, _counts[i])),
                ),
                _counter(
                  _counts[i],
                  () => _changeCount(i, -1),
                  _counts[i] < 9 ? () => _changeCount(i, 1) : null,
                  compact: true,
                ),
                const SizedBox(height: 9),
                Text(
                  ['vale 100', 'vale 10', 'vale 1'][i],
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              ],
            ),
            padding: 5,
          ),
        ),
      ),
    ),
  );

  void _changeCount(int i, int delta) {
    if (_counts[i] + delta < 0) return;
    setState(() {
      _counts[i] += delta;
      _feedback = null;
    });
    _persistGame();
  }

  void _checkGame() {
    final r = _roundData;
    final ok = _game == 0
        ? _cells.where((x) => x).length == r['target']
        : _game == 1
        ? _counts.every((n) => n == r['each'])
        : _counts[0] * 100 + _counts[1] * 10 + _counts[2] == r['number'];
    setState(() => _feedback = ok ? 'ok' : 'again');
  }

  Future<void> _nextRound() async {
    if (_round == 2) {
      setState(() => _gameDone = true);
      final completed = List<dynamic>.from(
        store.data['gamesCompleted'] as List? ?? [],
      );
      if (!completed.contains(studentGames[_game]['id'])) {
        completed.add(studentGames[_game]['id']);
      }
      await store.setValue('gamesCompleted', completed);
    } else {
      setState(() {
        _round++;
        _resetRound();
      });
    }
    _persistGame();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Widget _progress() {
    final entries = store.data['studentProgress'] is Map
        ? Map<String, dynamic>.from(store.data['studentProgress'] as Map)
        : <String, dynamic>{};
    if (entries['skills'] is List) {
      for (final skill in entries['skills'] as List) {
        if (skill is Map) {
          const labels = {
            'multiplication': 'Multiplicación',
            'place_value': 'Valor posicional',
            'reading_comprehension': 'Comprensión lectora',
            'problem_solving': 'Resolución de problemas',
            'fractions': 'Fracciones',
          };
          final name = labels[skill['code']] ?? skill['name'];
          if (name != null) entries['$name'] = skill;
        }
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Mi progreso', 32),
        const SizedBox(height: 7),
        const Text(
          'Cada paso cuenta. Compara tu camino contigo, a tu ritmo.',
          style: TextStyle(color: _muted, fontSize: 16, height: 1.45),
        ),
        const SizedBox(height: 20),
        ...[
          'Multiplicación',
          'Valor posicional',
          'Comprensión lectora',
          'Resolución de problemas',
          'Fracciones',
        ].map((name) {
          final raw = entries[name];
          final p = raw is num
              ? raw.toDouble()
              : raw is Map
              ? ((raw['masteryPercentage'] ?? raw['percentage']) as num?)
                    ?.toDouble()
              : null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading(name, 23),
                  const SizedBox(height: 10),
                  if (p == null)
                    const Text(
                      'Aún no hay una evaluación registrada. Tu siguiente descubrimiento está por venir.',
                      style: TextStyle(
                        fontSize: 15,
                        color: _muted,
                        height: 1.45,
                      ),
                    )
                  else ...[
                    Text(
                      '${formatMasteryPercentage(p)}% · ${raw is Map ? raw['label'] ?? _level(p) : _level(p)}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _purple,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: p / 100,
                        minHeight: 10,
                        color: _purple,
                        backgroundColor: _lilac,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Dominio autónomo · el apoyo se registra por separado',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                    if (raw is Map && raw['supportedPercentage'] is num)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${raw['supportedPercentage']}% · Logrado con apoyo',
                          style: const TextStyle(fontSize: 14, color: _muted),
                        ),
                      ),
                    if (raw is Map &&
                        raw['autonomyTrend'] is Map &&
                        raw['autonomyTrend']['label'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${raw['autonomyTrend']['label']}',
                          style: const TextStyle(fontSize: 14, color: _purple),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        }),
        _card(
          Row(
            children: [
              Mascot(size: 76, color: _color, mood: 'acierto'),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Pedir una pista también es aprender. Sigue explorando.',
                  style: TextStyle(fontSize: 17, height: 1.4),
                ),
              ),
            ],
          ),
          color: _teal,
        ),
      ],
    );
  }

  Widget _achievements() {
    final lessons = store.data['lessonsCompleted'] as List? ?? [];
    final games = store.data['gamesCompleted'] as List? ?? [];
    final badges = <Map<String, dynamic>>[
      {
        'title': 'Exploraste una lección',
        'text': 'Cada descubrimiento cuenta.',
        'earned': lessons.isNotEmpty,
        'color': _cream,
      },
      {
        'title': 'Mejora a tu ritmo',
        'text': 'Tu camino se construye paso a paso.',
        'earned': false,
        'color': _lilac,
      },
      {
        'title': 'Tu primera actividad',
        'text': 'Te animaste a seguir aprendiendo.',
        'earned': _done,
        'color': _teal,
      },
      {
        'title': 'Probaste y descubriste',
        'text': 'Exploraste los tres retos de un juego.',
        'earned': games.isNotEmpty,
        'color': _lilac,
      },
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Mis logros', 32),
        const SizedBox(height: 7),
        const Text(
          'Cada logro cuenta una parte de tu camino. Puedes volver a verlos aquí.',
          style: TextStyle(fontSize: 16, color: _muted, height: 1.45),
        ),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: .68,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: badges
              .map(
                (b) => _card(
                  Column(
                    children: [
                      _pill(
                        b['earned'] == true ? 'Ya es tuyo' : 'Por descubrir',
                        b['color'] as Color,
                        _purple,
                      ),
                      const SizedBox(height: 12),
                      Opacity(
                        opacity: b['earned'] == true ? 1 : .5,
                        child: Mascot(
                          size: 80,
                          color: _color,
                          mood: b['earned'] == true ? 'celebra' : 'feliz',
                        ),
                      ),
                      const SizedBox(height: 10),
                      _heading('${b['title']}', 18, align: TextAlign.center),
                      const SizedBox(height: 7),
                      Expanded(
                        child: Text(
                          '${b['text']}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  padding: 12,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 24),
        _heading('Un color para tu compañero', 23),
        const SizedBox(height: 8),
        const Text(
          'Elige cómo te acompaña tu ajolote.',
          style: TextStyle(fontSize: 15, color: _muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: List.generate(4, (i) {
            const names = ['rosa', 'azul', 'amarillo', 'lila'];
            const colors = [
              Color(0xFFF4B6C2),
              Color(0xFFA3D8EF),
              Color(0xFFFFE49A),
              Color(0xFFC7B8EA),
            ];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i == 3 ? 0 : 8),
                child: Semantics(
                  label: 'Color ${names[i]}',
                  selected: _color == names[i],
                  button: true,
                  child: InkWell(
                    onTap: () => store.setValue('mascotColor', names[i]),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: colors[i],
                        border: Border.all(
                          color: _color == names[i] ? _purple : _border,
                          width: _color == names[i] ? 3 : 1,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _color == names[i]
                          ? const Icon(Icons.check, color: _purple)
                          : null,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        _button('Ver mi progreso', () => _go('', tab: 3), secondary: true),
      ],
    );
  }

  Widget _axiView() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          Column(
            children: [
              Semantics(
                button: true,
                label: 'Toca a $appName',
                child: InkWell(
                  onTap: () =>
                      setState(() => _mascotMood = (_mascotMood + 1) % 4),
                  borderRadius: BorderRadius.circular(100),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Colors.white70,
                      shape: BoxShape.circle,
                    ),
                    child: Mascot(
                      size: 180,
                      color: _color,
                      mood: [
                        'feliz',
                        'pista',
                        'acierto',
                        'celebra',
                      ][_mascotMood],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '¡TÓCAME!',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _purple,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              _heading(
                'Hola, soy $appName, tu ajolote guía',
                30,
                align: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Te acompaño a tu ritmo: te doy pistas cuando las pides, celebro contigo y nunca te apuro.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.5),
              ),
            ],
          ),
          color: _lilac,
          radius: 32,
        ),
        const SizedBox(height: 22),
        _heading('Datos curiosos de los ajolotes', 24),
        const SizedBox(height: 14),
        ...List.generate(
          studentFacts.length,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _card(
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white,
                    child: _heading('${i + 1}', 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      studentFacts[i],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
              color: [_lilac, _teal, _cream, _coral, _yellow][i],
            ),
          ),
        ),
        const Text(
          'Datos por validar con docente antes de publicarse.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: _muted),
        ),
      ],
    ),
  );

  Future<void> _celebrate(String title, String message) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: _card(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheet),
                    child: const Text('Saltar'),
                  ),
                ),
                Mascot(size: 150, color: _color, mood: 'celebra'),
                const SizedBox(height: 12),
                _pill('UN PASO MÁS', _purple, Colors.white),
                const SizedBox(height: 14),
                _heading(title, 29, align: TextAlign.center),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, height: 1.45),
                ),
                const SizedBox(height: 20),
                _button('Volver al inicio', () => Navigator.pop(sheet)),
                const SizedBox(height: 12),
                _button('Practicar con juegos', () {
                  Navigator.pop(sheet);
                  _go('', tab: 2);
                }, secondary: true),
              ],
            ),
            color: _lilac,
            radius: 32,
          ),
        ),
      ),
    );
  }

  Widget _steps(int selected) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(
      3,
      (i) => Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 25,
              height: 25,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == selected
                    ? _purple
                    : i < selected
                    ? _teal
                    : Colors.white,
                border: Border.all(color: _border),
              ),
              alignment: Alignment.center,
              child: Text(
                i < selected ? '✓' : '${i + 1}',
                style: TextStyle(
                  fontSize: 12,
                  color: i == selected ? Colors.white : _purple,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                ['Tu código', 'Tu nombre', '¡A aprender!'][i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == selected ? FontWeight.w800 : FontWeight.w400,
                  color: i == selected ? _purple : _muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _mascotHalo(double size) => Container(
    width: size + 30,
    height: size + 30,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white70,
    ),
    child: Mascot(size: size, color: _color),
  );
  Widget _errorBox() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 14, top: 8),
          child: _card(
            Text(
              _error!,
              style: const TextStyle(color: _ink, fontSize: 15, height: 1.4),
            ),
            color: _cream,
          ),
        );
  Widget _backpackLine(IconData icon, String text, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _purple, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4)),
        ),
      ],
    ),
  );
  Widget _visual(Map<String, dynamic> v) => QuestionVisual(visual: v);
  Widget _fractionTiles(
    int parts,
    int painted, {
    List<bool>? cells,
    void Function(int)? onTap,
  }) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 310),
    child: GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: parts <= 2
            ? parts
            : parts <= 4
            ? 2
            : 4,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        mainAxisExtent: 76,
      ),
      itemCount: parts,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, i) {
        final selected = cells != null ? cells[i] : i < painted;
        return Semantics(
          label: 'Parte ${i + 1} de $parts${selected ? ', pintada' : ''}',
          selected: selected,
          button: onTap != null,
          child: InkWell(
            onTap: onTap == null ? null : () => onTap(i),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: selected ? _purple : Colors.white,
                border: Border.all(color: _purple, width: 2),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: selected
                  ? const Icon(Icons.check, color: Colors.white)
                  : null,
            ),
          ),
        );
      },
    ),
  );
  Widget _fraction(String numerator, String denominator) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _purple, width: 3)),
        ),
        child: _heading(numerator, 36),
      ),
      _heading(denominator, 36),
    ],
  );
  Widget _groups(int groups, int each) => Wrap(
    spacing: 10,
    runSpacing: 12,
    alignment: WrapAlignment.center,
    children: List.generate(
      groups,
      (_) => Container(
        width: math.min(102, 230 / (groups > 2 ? 3 : groups)),
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(60),
          border: Border.all(color: const Color(0xFFE3CE92), width: 2),
        ),
        child: Wrap(
          spacing: 5,
          runSpacing: 5,
          alignment: WrapAlignment.center,
          children: List.generate(
            each,
            (_) => Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: const Color(0xFFC89250),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF865925)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _blocks(List<int> counts) => Row(
    children: List.generate(
      3,
      (i) => Expanded(
        child: Column(
          children: [
            _heading(
              ['Centenas', 'Decenas', 'Unidades'][i],
              14,
              align: TextAlign.center,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: Center(child: _blockType(i, counts[i])),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _blockType(int type, int count) => Wrap(
    spacing: 4,
    runSpacing: 4,
    alignment: WrapAlignment.center,
    children: List.generate(
      count,
      (_) => Container(
        width: type == 0
            ? 28
            : type == 1
            ? 8
            : 14,
        height: type == 0
            ? 28
            : type == 1
            ? 52
            : 14,
        decoration: BoxDecoration(
          color: [
            _purple,
            const Color(0xFF226251),
            const Color(0xFF805615),
          ][type],
          border: Border.all(color: Colors.white),
          borderRadius: BorderRadius.circular(type == 2 ? 3 : 0),
        ),
      ),
    ),
  );
  Widget _counter(
    int value,
    VoidCallback minus,
    VoidCallback? plus, {
    bool compact = false,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final down = SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          padding: EdgeInsets.zero,
          onPressed: value > 0 ? minus : null,
          icon: const Icon(Icons.remove, size: 20),
          tooltip: 'Quitar una pieza',
        ),
      );
      final up = SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          padding: EdgeInsets.zero,
          onPressed: plus,
          icon: const Icon(Icons.add, size: 20),
          tooltip: 'Añadir una pieza',
        ),
      );
      final count = Text(
        '$value',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      );
      if (constraints.maxWidth < 106) {
        return Column(
          children: [
            count,
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 2,
              runSpacing: 2,
              children: [down, up],
            ),
          ],
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          down,
          Expanded(child: count),
          up,
        ],
      );
    },
  );
}

Widget _heading(String text, double size, {TextAlign? align}) => Text(
  text,
  textAlign: align,
  style: TextStyle(
    fontFamily: 'Baloo2',
      fontFamilyFallback: const ['Atkinson'],
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.1,
    color: _ink,
  ),
);
Widget _pill(String text, Color color, Color foreground) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(10),
  ),
  child: Text(
    text,
    style: TextStyle(
      color: foreground,
      fontSize: 12,
      fontWeight: FontWeight.w800,
    ),
  ),
);
Widget _symbol(String text, Color color, {double size = 54}) => Container(
  width: size,
  height: size,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(18),
  ),
  child: Text(
    text,
    style: const TextStyle(
      fontFamily: 'Baloo2',
      fontFamilyFallback: ['Atkinson'],
      fontSize: 32,
      fontWeight: FontWeight.w800,
      color: _purple,
    ),
  ),
);
Widget _card(
  Widget child, {
  Color color = Colors.white,
  Color border = _border,
  bool shadow = false,
  double radius = 22,
  double padding = 18,
}) => Container(
  width: double.infinity,
  padding: EdgeInsets.all(padding),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border, width: shadow ? 2 : 1),
    boxShadow: shadow
        ? [BoxShadow(color: border, offset: const Offset(0, 5))]
        : null,
  ),
  child: child,
);
Widget _tapCard({
  required Widget child,
  VoidCallback? onTap,
  Color color = Colors.white,
}) => Material(
  color: color,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(22),
    side: const BorderSide(color: _border, width: 2),
  ),
  child: InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(22),
    child: Padding(padding: const EdgeInsets.all(12), child: child),
  ),
);
Widget _button(
  String text,
  VoidCallback? onPressed, {
  bool secondary = false,
}) => Container(
  width: double.infinity,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    boxShadow: onPressed == null
        ? null
        : [
            BoxShadow(
              color: secondary ? _border : _shadow,
              offset: const Offset(0, 4),
            ),
          ],
  ),
  child: FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      backgroundColor: secondary ? Colors.white : _purple,
      foregroundColor: secondary ? _ink : Colors.white,
      disabledBackgroundColor: const Color(0xFFA9A4D6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: secondary ? _border : _purple, width: 2),
      ),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
    ),
  ),
);
Widget _smallButton(IconData icon, String tooltip, VoidCallback action) =>
    Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        border: Border.all(color: _border, width: 2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: IconButton(
        onPressed: action,
        icon: Icon(icon, size: 20),
        tooltip: tooltip,
        padding: EdgeInsets.zero,
      ),
    );
String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  return words
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0])
      .join()
      .toUpperCase();
}

String _shortName(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  return words.length < 2 ? name : '${words.first} ${words[1][0]}.';
}

Color _avatarColor(Map<String, dynamic> student) {
  final raw = '${student['avatarColor'] ?? ''}'.replaceAll('#', '');
  return raw.length == 6
      ? Color(int.tryParse('FF$raw', radix: 16) ?? 0xFFECE8FF)
      : _lilac;
}

String _level(double p) => p < 25
    ? 'Necesita apoyo'
    : p < 50
    ? 'En proceso'
    : p < 75
    ? 'Logrado'
    : 'Dominado';
String _emoji(String code) =>
    const {
      'cat': '🐱',
      'dog': '🐶',
      'rabbit': '🐰',
      'bird': '🐦',
      'fish': '🐟',
      'turtle': '🐢',
      'butterfly': '🦋',
      'frog': '🐸',
      'bear': '🐻',
      'lion': '🦁',
      'elephant': '🐘',
      'owl': '🦉',
    }[code] ??
    '✦';
