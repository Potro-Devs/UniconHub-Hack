import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'local_database.dart';
import 'learning_pack.dart';
import 'bundled_content.dart';
import '../features/file_exchange.dart';

class ApiFailure implements Exception {
  final String code, message;
  final int status;
  ApiFailure(this.code, this.message, [this.status = 0]);
  @override
  String toString() => message;
}

class AxiStore extends ChangeNotifier {
  AxiStore({
    this.studentOnly = false,
    LocalDatabase? database,
    http.Client? client,
  }) : _database = database ?? LocalDatabase(),
       _client = client ?? http.Client();
  final bool studentOnly;
  final LocalDatabase _database;
  final http.Client _client;
  final _secure = const FlutterSecureStorage();
  Map<String, dynamic> data = seed();
  String? _token;
  bool ready = false, online = false, syncing = false;
  Timer? _timer;
  Future<void> _writes = Future.value();
  int _sessionVersion = 0;
  void _sameSession(int version) {
    if (version != _sessionVersion) {
      throw ApiFailure(
        'SESSION_CHANGED',
        'La cuenta cambió. La operación anterior permanece en su cuenta original.',
      );
    }
  }

  String get role => data['role'] as String? ?? 'access';
  String get teacherName => data['teacherName'] as String? ?? 'Laura Méndez';
  String get studentName => data['studentName'] as String? ?? 'Sofía';
  String get groupCode => data['groupCode'] as String? ?? 'MAPA3A';
  Map<String, dynamic> get currentGroup => data['joinGroup'] is Map
      ? Map<String, dynamic>.from(data['joinGroup'])
      : maps(data['groups'])
                .where((g) => g['id'] == data['groupId'])
                .firstOrNull ??
            {};
  String get groupLabel => currentGroup['grade'] != null
      ? '${currentGroup['grade']}.º ${currentGroup['section'] ?? ''}'.trim()
      : isDemo && data['localPackMode'] != true
      ? '3.º A'
      : groupCode;
  String get schoolYear =>
      '${currentGroup['schoolYear'] ?? (isDemo ? '2026–2027' : 'Ciclo escolar')}';
  String get apiBase =>
      data['apiBase'] as String? ??
      const String.fromEnvironment(
        'AXI_API_BASE',
        defaultValue: 'http://10.0.2.2:3000/api/v1',
      );
  bool get isDemo => data['demo'] != false;
  List<Map<String, dynamic>> get students => maps(data['students']);
  List<Map<String, dynamic>> get assignments => maps(data['assignments']);
  List<Map<String, dynamic>> get scans => maps(data['scans']);
  List<Map<String, dynamic>> get outbox => maps(data['outbox']);
  int get pendingCount =>
      outbox.length + scans.where((s) => s['status'] == 'queued').length;
  static List<Map<String, dynamic>> maps(dynamic raw) =>
      (raw is List ? raw : [])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();

  Future<void> init() async {
    data = await _database.read() ?? seed();
    data['scans'] = scans
        .map((s) => s['status'] == 'reading' ? ({...s, 'status': 'queued'}) : s)
        .toList();
    _token = await _secure.read(key: 'axi.mobile.token');
    if (!isDemo && _token == null) data['role'] = 'access';
    if (studentOnly && !['student', 'access'].contains(role)) {
      data['role'] = 'access';
    }
    ready = true;
    notifyListeners();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(sync()),
    );
  }

  Future<void> persist() {
    final snapshot = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
    _writes = _writes.catchError((_) {}).then((_) => _database.write(snapshot));
    notifyListeners();
    return _writes;
  }

  Future<void> setValue(String key, dynamic value) async {
    if (key == 'apiBase' && value != apiBase) {
      await logout();
      _sessionVersion++;
      online = false;
    }
    data[key] = value;
    await persist();
  }

  Future<void> setRole(String value) async {
    _sessionVersion++;
    if (studentOnly && !['student', 'access'].contains(value)) return;
    if (isDemo && _token == null && value != 'access') {
      data['role'] = value;
      if (value == 'student') data['studentJoined'] = false;
      await persist();
      return;
    }
    if (!isDemo && value != role) _stash();
    _token = null;
    await _secure.delete(key: 'axi.mobile.token');
    final vault = data['vault'];
    final base = apiBase;
    data = seed()
      ..['apiBase'] = base
      ..['vault'] = vault ?? {}
      ..['role'] = value;
    await persist();
  }

  void _stash() {
    if (isDemo || data['owner'] == null) return;
    final vault = Map<String, dynamic>.from(data['vault'] as Map? ?? {});
    vault['${data['owner']}'] = Map<String, dynamic>.from(data)
      ..remove('vault');
    data['vault'] = vault;
  }

  Future<dynamic> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    bool auth = true,
    String? mutationId,
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final version = _sessionVersion;
    if (auth && _token == null) {
      throw ApiFailure(
        'AUTH_REQUIRED',
        'Inicia sesión con tu cuenta escolar para sincronizar.',
      );
    }
    try {
      final uri = Uri.parse('${apiBase.replaceAll(RegExp(r'/$'), '')}$path');
      final headers = {
        'content-type': 'application/json',
        if (auth) 'authorization': 'Bearer $_token',
        'Idempotency-Key': ?mutationId,
      };
      final response =
          await (method == 'GET'
                  ? _client.get(uri, headers: headers)
                  : _client.post(
                      uri,
                      headers: headers,
                      body: jsonEncode(body ?? {}),
                    ))
              .timeout(timeout);
      _sameSession(version);
      online = true;
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        final error = Map<String, dynamic>.from(decoded['error'] as Map? ?? {});
        throw ApiFailure(
          '${error['code'] ?? 'API_ERROR'}',
          '${error['message'] ?? 'No se pudo completar la solicitud.'}',
          response.statusCode,
        );
      }
      return decoded['data'];
    } on ApiFailure {
      rethrow;
    } on Object {
      _sameSession(version);
      online = false;
      throw ApiFailure(
        'OFFLINE',
        'Sin conexión con la escuela. Tus cambios siguen guardados en este teléfono.',
      );
    }
  }

  Future<void> _session(Map<String, dynamic> result) async {
    _sessionVersion++;
    final user = Map<String, dynamic>.from(
      result['user'] as Map? ?? result['student'] as Map? ?? {},
    );
    final token = result['token'] as String?;
    if (token == null) {
      throw ApiFailure(
        'SESSION_INVALID',
        'La escuela no devolvió una sesión válida.',
      );
    }
    final userRole =
        '${user['role'] ?? (result['student'] != null ? 'student' : 'teacher')}';
    if (studentOnly && userRole != 'student') {
      throw ApiFailure(
        'STUDENT_ONLY',
        'Esta versión es exclusiva para alumnos.',
      );
    }
    _stash();
    final vault = Map<String, dynamic>.from(data['vault'] as Map? ?? {});
    final owner =
        '${apiBase.replaceAll(RegExp(r'/$'), '')}:${user['schoolId'] ?? result['group']?['schoolId'] ?? 'school'}:$userRole:${user['id']}';
    final base = apiBase;
    final enteredGroupCode = groupCode;
    final enteredGroup = result['group'] ?? data['joinGroup'];
    data = Map<String, dynamic>.from(vault[owner] as Map? ?? seed())
      ..['vault'] = vault
      ..['owner'] = owner
      ..['apiBase'] = base
      ..['demo'] = false
      ..['role'] = userRole
      ..['session'] = user;
    if (vault[owner] == null) {
      data['students'] = [];
      data['assignments'] = [];
      data['scans'] = [];
      data.remove('analytics');
      data.remove('studentProgress');
    }
    if (userRole == 'student') {
      data['groupCode'] =
          (enteredGroup is Map ? enteredGroup['joinCode'] : null) ??
          enteredGroupCode;
      if (enteredGroup is Map) data['joinGroup'] = enteredGroup;
      data['studentName'] =
          user['displayName'] ?? user['firstNames'] ?? 'Alumno';
      data['studentId'] = user['id'];
      data['studentJoined'] = true;
    } else {
      data['teacherName'] = user['fullName'] ?? 'Docente';
    }
    _token = token;
    await _secure.write(key: 'axi.mobile.token', value: token);
    await persist();
  }

  Future<bool> signIn(String email, String password) async {
    await _session(
      Map<String, dynamic>.from(
        await request(
          '/auth/login',
          method: 'POST',
          auth: false,
          body: {'email': email.trim(), 'password': password},
        ),
      ),
    );
    await refresh();
    return true;
  }

  /// Acceso rápido con las cuentas demo del servidor: los mismos datos que la web.
  Future<void> quickLogin(String role) async {
    await _session(
      Map<String, dynamic>.from(
        await request(
          '/auth/quick-login/$role',
          method: 'POST',
          auth: false,
          timeout: const Duration(seconds: 6),
        ),
      ),
    );
    try {
      await refresh();
    } on ApiFailure {
      // La sesión ya es válida; el botón Sincronizar reintenta la descarga.
    }
  }

  Future<void> logout() async {
    _sessionVersion++;
    _stash();
    final vault = data['vault'];
    final base = apiBase;
    data = seed()
      ..['vault'] = vault ?? {}
      ..['apiBase'] = base;
    _token = null;
    await _secure.delete(key: 'axi.mobile.token');
    await persist();
  }

  Future<bool> joinGroup(String code) async {
    code = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      throw ApiFailure(
        'INVALID_CODE',
        'Escribe las seis letras o números de tu grupo.',
      );
    }
    if ((data['localPackMode'] == true && code == groupCode) ||
        (isDemo && code == 'MAPA3A')) {
      data['groupCode'] = code;
      data['demoJoin'] = true;
      await persist();
      return true;
    }
    final result = Map<String, dynamic>.from(
      await request(
        '/auth/student-join',
        method: 'POST',
        auth: false,
        body: {'joinCode': code},
      ),
    );
    data['students'] = result['students'];
    data['groupCode'] = code;
    data['demoJoin'] = false;
    data['demo'] = false;
    data['joinGroup'] = result['group'];
    await persist();
    return true;
  }

  Future<Map<String, dynamic>> selectStudent(Map student) async {
    if (data['demoJoin'] == true || isDemo) {
      return {'step': 'verify', 'imageCount': 1, 'demo': true};
    }
    final result = Map<String, dynamic>.from(
      await request(
        '/auth/student-join/select',
        method: 'POST',
        auth: false,
        body: {'joinCode': groupCode, 'studentId': student['id']},
      ),
    );
    if (result['token'] != null) {
      await _session(result);
      await refresh();
      return {'step': 'signed_in'};
    }
    return result;
  }

  Future<bool> confirmStudentSecret(Map student, List<String> images) async {
    if (data['demoJoin'] == true || isDemo) {
      await chooseStudent(student);
      return true;
    }
    final result = Map<String, dynamic>.from(
      await request(
        '/auth/student-join/secret',
        method: 'POST',
        auth: false,
        body: {
          'joinCode': groupCode,
          'studentId': student['id'],
          'images': images,
        },
      ),
    );
    await _session(result);
    await refresh();
    return true;
  }

  Future<void> chooseStudent(Map student) async {
    _sessionVersion++;
    if (!isDemo && _token == null) {
      throw ApiFailure('AUTH_REQUIRED', 'Confirma tu imagen con la escuela.');
    }
    const keys = [
      'studentAnswers',
      'studentAnswerDrafts',
      'studentHints',
      'lessonsCompleted',
      'gamesCompleted',
      'studentGame',
      'studentActivityDone',
      'mascotColor',
      'studentProgress',
      'completedActivities',
    ];
    final states = Map<String, dynamic>.from(
      data['studentStates'] as Map? ?? {},
    );
    if (data['studentId'] != null) {
      states['${data['studentId']}'] = {
        for (final key in keys)
          if (data[key] != null) key: data[key],
      };
    }
    final restored = Map<String, dynamic>.from(
      states['${student['id']}'] as Map? ?? {},
    );
    for (final key in keys) {
      data.remove(key);
      if (restored.containsKey(key)) data[key] = restored[key];
    }
    data['studentStates'] = states;
    data['studentName'] = student['displayName'] ?? student['name'] ?? 'Sofía';
    data['studentId'] = student['id'];
    data['studentJoined'] = true;
    data['role'] = 'student';
    await persist();
  }

  Future<void> refresh() async {
    if (isDemo || _token == null) return;
    if (role == 'student') {
      data['assignments'] = await request(
        '/diagnostics/students/${data['studentId']}/assignments',
      );
      data['studentProgress'] = await request(
        '/diagnostics/students/${data['studentId']}/progress',
      );
    } else if (role == 'teacher') {
      final groups = maps(await request('/groups'));
      data['groups'] = groups;
      if (groups.isNotEmpty) {
        final id = groups.first['id'];
        data['groupId'] = id;
        data['groupCode'] = groups.first['joinCode'];
        data['students'] = maps(await request('/groups/$id/students'))
            .map(
              (s) => {
                ...s,
                'name': '${s['firstNames'] ?? ''} ${s['lastNames'] ?? ''}'
                    .trim(),
              },
            )
            .toList();
        data['assignments'] = await request(
          '/assessments/groups/$id/assignments',
        );
        data['curriculum'] = await request('/curriculum/groups/$id');
        data['analytics'] = await request('/analytics/groups/$id');
      }
    } else if (role == 'director') {
      data['schoolAnalytics'] = await request('/analytics/school');
    }
    await persist();
  }

  Future<Map<String, dynamic>> loadStudentProfile(dynamic studentId) async {
    final key = '${data['groupId']}:$studentId';
    final cached = (data['studentProfiles'] as Map?)?[key];
    try {
      final profile = Map<String, dynamic>.from(
        await request(
          '/analytics/groups/${data['groupId']}/students/$studentId',
        ),
      );
      data['studentProfiles'] = {
        ...data['studentProfiles'] as Map? ?? {},
        key: profile,
      };
      await persist();
      return profile;
    } on ApiFailure catch (e) {
      if (e.code == 'OFFLINE' && cached is Map) {
        return Map<String, dynamic>.from(cached);
      }
      rethrow;
    }
  }

  Future<void> createGroup(int grade, String section, String year) async {
    if (isDemo) {
      data['extraGroups'] = [
        ...maps(data['extraGroups']),
        {'name': '$grade.º $section', 'year': year},
      ];
      await persist();
      return;
    }
    await request(
      '/groups',
      method: 'POST',
      body: {'grade': grade, 'section': section, 'schoolYear': year},
    );
    await refresh();
  }

  Future<List<Map<String, dynamic>>> openAssignment(Map assignment) async {
    if (assignment['modality'] == 'paper' ||
        assignment['isScreenLocked'] == true) {
      throw ApiFailure(
        'SCREEN_LOCKED',
        'Esta actividad se responde en papel con tu docente.',
      );
    }
    var questions = maps(assignment['questions']);
    if (!isDemo && questions.isEmpty) {
      final result = Map<String, dynamic>.from(
        await request('/diagnostics/assignments/${assignment['id']}/start'),
      );
      questions = maps(result['questions']);
      final list = assignments;
      final i = list.indexWhere((a) => a['id'] == assignment['id']);
      if (i >= 0) {
        list[i]['questions'] = questions;
        data['assignments'] = list;
      }
    }
    data['activeAssignmentId'] = assignment['id'];
    data['activeQuestions'] = questions;
    await persist();
    return questions;
  }

  Future<void> _enqueue(
    String path,
    Map<String, dynamic> body, {
    String? identity,
  }) async {
    final ops = outbox;
    final key = identity ?? const Uuid().v4();
    if (!ops.any((op) => op['id'] == key)) {
      ops.add({
        'id': key,
        'owner': data['owner'],
        'path': path,
        'body': body,
        'createdAt': DateTime.now().toIso8601String(),
      });
    }
    data['outbox'] = ops;
    await persist();
  }

  Future<void> saveStudentAnswer(
    dynamic assignmentId,
    int position,
    String? optionLabel,
    int hintLevel,
  ) async {
    final version = _sessionVersion;
    final saved = Map<String, dynamic>.from(
      data['studentAnswers'] as Map? ?? {},
    );
    final key = '$assignmentId:$position';
    saved[key] = {
      'assignmentId': assignmentId,
      'position': position,
      'optionLabel': optionLabel,
      'hintLevel': hintLevel,
    };
    data['studentAnswers'] = saved;
    await persist();
    _sameSession(version);
    if (isDemo || '$assignmentId'.startsWith('local-')) return;
    final questions = maps(data['activeQuestions']);
    final q = questions
        .where((q) => (q['position'] ?? questions.indexOf(q) + 1) == position)
        .firstOrNull;
    if (q == null) {
      throw ApiFailure(
        'NOT_DOWNLOADED',
        'Descarga esta actividad con tu docente antes de responder.',
      );
    }
    final option = maps(q['options'])
        .where((o) => o['label'] == optionLabel)
        .firstOrNull;
    if (option == null) return;
    final qid = q['id'] ?? q['questionId'];
    final serverLevel =
        ((data['hintServerLevels'] as Map?)?['$assignmentId:$qid'] as num? ??
                q['maxHintLevelUsed'] as num? ??
                0)
            .toInt();
    for (var level = serverLevel + 1; level <= hintLevel; level++) {
      await _enqueue(
        '/diagnostics/assignments/$assignmentId/questions/$qid/hints',
        {'level': level},
        identity: '$assignmentId:$qid:hint:$level',
      );
    }
    await _enqueue('/diagnostics/assignments/$assignmentId/answer', {
      'questionId': qid,
      'selectedOptionId': option['id'],
    }, identity: '$assignmentId:$qid:answer');
  }

  Future<void> completeActivity(dynamic assignmentId) async {
    final version = _sessionVersion;
    final completed = List<dynamic>.from(
      data['completedActivities'] as List? ?? [],
    );
    if (!completed.contains(assignmentId)) completed.add(assignmentId);
    data['completedActivities'] = completed;
    await persist();
    _sameSession(version);
    if (!isDemo && !'$assignmentId'.startsWith('local-')) {
      await _enqueue(
        '/diagnostics/assignments/$assignmentId/complete',
        {},
        identity: '$assignmentId:complete',
      );
    }
  }

  Future<String> requestStudentHint(
    dynamic assignmentId,
    int position,
    int level,
  ) async {
    final questions = maps(data['activeQuestions']);
    final q = questions
        .where((q) => (q['position'] ?? questions.indexOf(q) + 1) == position)
        .firstOrNull;
    if (q == null || level < 1 || level > 3) {
      throw ApiFailure(
        'HINT_UNAVAILABLE',
        'No hay otra pista descargada para este reactivo.',
      );
    }
    final hints = q['hints'] as List? ?? [];
    if (hints.length >= level) {
      final hint = hints[level - 1];
      return hint is Map ? '${hint['text'] ?? hint['hint'] ?? ''}' : '$hint';
    }
    final qid = q['id'] ?? q['questionId'];
    final result = Map<String, dynamic>.from(
      await request(
        '/diagnostics/assignments/$assignmentId/questions/$qid/hints',
        method: 'POST',
        body: {'level': level},
      ),
    );
    final text = '${result['hint']}';
    final updated = List<dynamic>.from(hints);
    while (updated.length < level) {
      updated.add('');
    }
    updated[level - 1] = text;
    q['hints'] = updated;
    data['activeQuestions'] = questions;
    data['hintServerLevels'] = {
      ...data['hintServerLevels'] as Map? ?? {},
      '$assignmentId:$qid': level,
    };
    final list = assignments;
    final i = list.indexWhere((a) => a['id'] == assignmentId);
    if (i >= 0) {
      list[i]['questions'] = questions;
      data['assignments'] = list;
    }
    await persist();
    return text;
  }

  Future<void> savePaperCapture(
    dynamic studentId,
    List<dynamic> answers,
    bool supportUsed, {
    dynamic assignmentId,
  }) async {
    final version = _sessionVersion;
    final id =
        assignmentId ??
        data['captureAssignmentId'] ??
        assignments.where((a) => a['modality'] == 'paper').firstOrNull?['id'];
    final capture = {
      'assignmentId': id,
      'studentId': studentId,
      'answers': answers,
      'supportUsed': supportUsed,
      'savedAt': DateTime.now().toIso8601String(),
    };
    data['localCaptures'] = [
      ...maps(
        data['localCaptures'],
      ).where((c) => !(c['assignmentId'] == id && c['studentId'] == studentId)),
      capture,
    ];
    await persist();
    _sameSession(version);
    if (isDemo || id == null || '$id'.startsWith('local-')) return;
    final assignment = assignments.where((a) => a['id'] == id).firstOrNull;
    final questions = maps(assignment?['questions']);
    if (questions.isEmpty) {
      throw ApiFailure(
        'NOT_DOWNLOADED',
        'La captura está guardada localmente. Descarga los reactivos de la prueba para sincronizarla.',
      );
    }
    final resolved = <String, dynamic>{};
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final value = i < answers.length ? answers[i] : null;
      final label = value is Map ? value['optionLabel'] : value;
      final option = maps(q['options'])
          .where((o) => o['label'] == label)
          .firstOrNull;
      resolved['${q['id']}'] = option?['id'];
    }
    await _enqueue('/paper/assignments/$id/capture/$studentId', {
      'answers': resolved,
      'supportUsed': supportUsed,
    }, identity: 'paper:$id:$studentId');
  }

  Future<void> createAssignment(
    String title,
    String modality,
    List<dynamic> ids,
  ) async {
    if (isDemo) {
      data['assignments'] = [
        ...assignments,
        {
          'id': 'local-${const Uuid().v4()}',
          'title': title,
          'modality': modality,
          'questionCount': 4,
          'status': 'pending',
          'demo': true,
          'isScreenLocked': modality == 'paper',
        },
      ];
      await persist();
      return;
    }
    final skill = title.toLowerCase().contains('fracc')
        ? 'fractions'
        : title.toLowerCase().contains('valor')
        ? 'place_value'
        : title.toLowerCase().contains('lect')
        ? 'reading_comprehension'
        : title.toLowerCase().contains('problema')
        ? 'problem_solving'
        : 'multiplication';
    final result = await request(
      '/assessments/groups/${data['groupId']}/assignments',
      method: 'POST',
      body: {
        'title': title,
        'modality': modality,
        'skills': [skill],
        if (ids.isNotEmpty) 'studentIds': ids,
      },
    );
    data['assignments'] = [...assignments, result];
    await persist();
  }

  Future<void> sync() async {
    if (syncing || isDemo || _token == null) return;
    final version = _sessionVersion;
    syncing = true;
    notifyListeners();
    try {
      await request('/health', auth: false);
      final ops = outbox;
      for (final op in List<Map<String, dynamic>>.from(ops)) {
        _sameSession(version);
        if (op['owner'] != data['owner']) continue;
        if (op['blocked'] == true) continue;
        try {
          await request(
            '${op['path']}',
            method: 'POST',
            body: Map<String, dynamic>.from(op['body']),
            mutationId: '${op['id']}',
          );
        } on ApiFailure catch (e) {
          _sameSession(version);
          // A previous delivery may have succeeded before the connection dropped.
          // Keep conflicts for explicit review; never silently overwrite a school record.
          op['error'] = e.message;
          op['blocked'] =
              e.status >= 400 &&
              e.status < 500 &&
              e.status != 401 &&
              e.status != 429;
          data['outbox'] = outbox
              .map((current) => current['id'] == op['id'] ? op : current)
              .toList();
          await persist();
          if (op['blocked'] == true) continue;
          break;
        }
        data['outbox'] = outbox
            .where((item) => item['id'] != op['id'])
            .toList();
        await persist();
      }
      if (version == _sessionVersion && role == 'teacher') {
        for (final scan
            in scans.where((s) => s['status'] == 'queued').toList()) {
          _sameSession(version);
          try {
            await processScan('${scan['id']}');
          } on ApiFailure {
            break;
          }
        }
      }
    } on ApiFailure {
      /* Offline is a state, not data loss. */
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> resolveOperation(String id, {required bool retry}) async {
    final ops = outbox;
    if (retry) {
      final op = ops.firstWhere((o) => o['id'] == id);
      op.remove('blocked');
      op.remove('error');
    } else {
      ops.removeWhere((o) => o['id'] == id);
    }
    data['outbox'] = ops;
    await persist();
  }

  Future<Uint8List> downloadPdf(
    dynamic assignmentId, {
    bool hints = false,
  }) async {
    final version = _sessionVersion;
    final cached = (data['pdfCache'] as Map?)?['$assignmentId:$hints'];
    if (cached is String) return base64Decode(cached);
    if (_token == null) {
      throw ApiFailure(
        'AUTH_REQUIRED',
        'Conecta tu cuenta para descargar el PDF de la escuela.',
      );
    }
    final response = await _client
        .get(
          Uri.parse(
            '$apiBase/paper/assignments/$assignmentId/${hints ? 'hints-pdf' : 'pdf'}',
          ),
          headers: {'authorization': 'Bearer $_token'},
        )
        .timeout(const Duration(seconds: 30));
    _sameSession(version);
    if (response.statusCode != 200) {
      throw ApiFailure('PDF_FAILED', 'No se pudo descargar el PDF.');
    }
    data['pdfCache'] = {
      ...data['pdfCache'] as Map? ?? {},
      '$assignmentId:$hints': base64Encode(response.bodyBytes),
    };
    await persist();
    return response.bodyBytes;
  }

  Future<void> downloadPaperPdf(dynamic assignmentId, bool hints) async {
    await FileExchange.shareBytes(
      await downloadPdf(assignmentId, hints: hints),
      hints ? 'axi-pistas.pdf' : 'axi-evaluacion.pdf',
      'application/pdf',
    );
  }

  Future<void> cachePaperAssignment(Map<String, dynamic> assignment) async {
    if (isDemo || maps(assignment['questions']).isNotEmpty) return;
    final detail = Map<String, dynamic>.from(
      await request('/assessments/assignments/${assignment['id']}'),
    );
    final list = assignments;
    final i = list.indexWhere((a) => a['id'] == assignment['id']);
    if (i >= 0) {
      list[i]['questions'] = detail['questions'];
      data['assignments'] = list;
      await persist();
    }
  }

  Future<void> queueScan({
    required Uint8List crop,
    required dynamic assignmentId,
    required dynamic studentId,
    required int questionCount,
  }) async {
    data['scans'] = [
      ...scans,
      {
        'id': const Uuid().v4(),
        'assignmentId': assignmentId,
        'studentId': studentId,
        'questionCount': questionCount,
        'imageBase64': base64Encode(crop),
        'status': 'queued',
        'createdAt': DateTime.now().toIso8601String(),
      },
    ];
    await persist();
  }

  Future<void> processScan(String id) async {
    final version = _sessionVersion;
    if (isDemo) {
      throw ApiFailure(
        'AUTH_REQUIRED',
        'Las capturas demo se guardan localmente. Inicia sesión docente para usar Gemini.',
      );
    }
    final list = scans;
    final scan = list.firstWhere((s) => s['id'] == id);
    if (scan['status'] == 'confirmed') return;
    scan['status'] = 'reading';
    data['scans'] = list;
    await persist();
    _sameSession(version);
    try {
      final result = Map<String, dynamic>.from(
        await request(
          '/mobile/scans/read',
          method: 'POST',
          body: {
            'imageBase64': scan['imageBase64'],
            'mimeType': 'image/jpeg',
            'questionCount': scan['questionCount'],
            'anonymousCropConfirmed': true,
          },
        ),
      );
      scan['answers'] = result['answers'];
      scan['warnings'] = result['warnings'];
      scan['status'] = 'needs_review';
      scan.remove('error');
    } catch (e) {
      scan['status'] = 'queued';
      scan['error'] = '$e';
      rethrow;
    } finally {
      if (version == _sessionVersion) {
        data['scans'] = scans
            .map((current) => current['id'] == id ? scan : current)
            .toList();
        await persist();
      }
    }
  }

  Future<void> confirmScan(
    String id,
    List<String?> answers,
    bool supportUsed,
  ) async {
    final version = _sessionVersion;
    final list = scans;
    final scan = list.firstWhere((s) => s['id'] == id);
    await savePaperCapture(
      scan['studentId'],
      answers,
      supportUsed,
      assignmentId: scan['assignmentId'],
    );
    _sameSession(version);
    scan['answers'] = answers;
    scan['status'] = 'confirmed';
    scan['supportUsed'] = supportUsed;
    scan.remove('imageBase64');
    data['scans'] = scans
        .map((current) => current['id'] == id ? scan : current)
        .toList();
    await persist();
  }

  Future<void> importLearningPack() async {
    final version = _sessionVersion;
    final pack = await FileExchange.readJson();
    _sameSession(version);
    if (pack == null) return;
    await installLearningPack(pack);
  }

  Future<void> installLearningPack(Map<String, dynamic> raw) async {
    final pack = validateLearningPack(raw);
    if (!isDemo && pack['groupCode'] != groupCode) {
      throw ApiFailure(
        'GROUP_MISMATCH',
        'El paquete corresponde a otro grupo.',
      );
    }
    final incoming = maps(pack['assignments']);
    data['assignments'] = incoming
        .map(
          (a) => {...a, 'id': 'local-${a['id']}', 'offlineSourceId': a['id']},
        )
        .toList();
    data['groupCode'] = pack['groupCode'] ?? groupCode;
    data['importedPack'] = true;
    data['packId'] = pack['packId'];
    if (isDemo) {
      data['localPackMode'] = true;
      final learners = maps(pack['students']);
      if (learners.isNotEmpty) data['students'] = learners;
      data['studentJoined'] = false;
    }
    await persist();
  }

  Future<void> exportLearningPack() async {
    if (!isDemo) {
      for (final a in assignments) {
        await cachePaperAssignment(a);
      }
    }
    await FileExchange.shareJson(
      await createLearningPack(),
      'axi-actividades.axi',
    );
  }

  Future<Map<String, dynamic>> createLearningPack() async {
    final packId = const Uuid().v4();
    final roster = <String, dynamic>{};
    final learners = <Map<String, dynamic>>[];
    for (var i = 0; i < students.length; i++) {
      final localId = 'tarjeta-${i + 1}';
      roster[localId] = students[i]['id'];
      learners.add({
        'id': localId,
        'alias': 'Tarjeta ${(i + 1).toString().padLeft(2, '0')}',
      });
    }
    final safe = assignments
        .map(
          (a) => {
            'id': a['id'],
            'title': a['title'],
            'modality': a['modality'],
            'questionCount': a['questionCount'],
            'questions': maps(a['questions'])
                .map(
                  (q) => {
                    'id': q['id'],
                    'position': q['position'],
                    'prompt': q['prompt'] ?? q['stem'],
                    'hints': q['hints'],
                    if (q['visual'] != null) 'visual': q['visual'],
                    'options': maps(q['options'])
                        .map(
                          (o) => {
                            'id': o['id'],
                            'label': o['label'],
                            'text': o['text'],
                          },
                        )
                        .toList(),
                  },
                )
                .toList(),
          },
        )
        .toList();
    data['packRosters'] = {
      ...data['packRosters'] as Map? ?? {},
      packId: roster,
    };
    await persist();
    return {
      'format': 'axi-learning-pack-v1',
      'packId': packId,
      'groupCode': groupCode,
      'learners': learners,
      'assignments': safe,
    };
  }

  Future<void> exportStudentResponses() => FileExchange.shareJson({
    'format': 'axi-responses-v1',
    'groupCode': groupCode,
    'packId': data['packId'],
    'studentLocalId': data['studentId'],
    'studentAlias': studentName,
    'answers': data['studentAnswers'] ?? {},
  }, 'axi-respuestas.axi');
  Future<void> importStudentResponses() async {
    final version = _sessionVersion;
    final pack = await FileExchange.readJson();
    _sameSession(version);
    if (pack == null) return;
    if (pack['format'] != 'axi-responses-v1' ||
        pack['groupCode'] != groupCode ||
        pack['answers'] is! Map) {
      throw ApiFailure(
        'INVALID_PACK',
        'El archivo no corresponde a las respuestas de este grupo.',
      );
    }
    final roster = (data['packRosters'] as Map?)?[pack['packId']] as Map?;
    data['importedResponses'] = [
      ...maps(data['importedResponses']),
      {...pack, 'resolvedStudentId': roster?[pack['studentLocalId']]},
    ];
    await persist();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _client.close();
    super.dispose();
  }

  static Map<String, dynamic> seed() {
    const names = [
      'Sofía Ramírez',
      'Mateo García',
      'Valentina López',
      'Santiago Hernández',
      'Camila Pérez',
      'Emiliano Martínez',
      'Lucía Torres',
      'Diego Flores',
      'Mariana Cruz',
    ];
    return {
      'role': 'access',
      'demo': true,
      'studentJoined': false,
      'groupCode': 'MAPA3A',
      'teacherName': 'Laura Méndez',
      'studentName': 'Sofía',
      'students': List.generate(45, (i) {
        final name = names[i % names.length];
        final parts = name.split(' ');
        final percent = [18, 38, 62, 82, 44, 72, 22, 90, 56][i % 9];
        return {
          'id': i + 1,
          'name': '$name${i >= 9 ? ' ${i ~/ 9 + 1}' : ''}',
          'displayName': '${parts.first} ${parts.last[0]}.',
          'initials': '${parts.first[0]}${parts.last[0]}',
          'avatarColor': '#E8E3FF',
          'color': 0xFFE8E3FF,
          'percent': percent,
          'mastery': percent,
          'autonomous': percent,
          'support': 12,
          'skills': {
            'fractions': percent,
            'multiplication': 62,
            'place_value': 74,
            'problem_solving': 48,
            'reading_comprehension': 56,
          },
        };
      }),
      'assignments': [
        {
          'id': 'demo-screen',
          'title': 'Multiplicación · práctica',
          'modality': 'screen',
          'questionCount': 4,
          'status': 'pending',
          'demo': true,
          'questions': List.generate(
            studentQuestions.length,
            (i) => {
              ...studentQuestions[i],
              'id': i + 1,
              'position': i + 1,
              'options': List.generate(
                (studentQuestions[i]['options'] as List).length,
                (j) => {
                  'id': i * 4 + j + 1,
                  'label': 'ABCD'[j],
                  'text': studentQuestions[i]['options'][j],
                },
              ),
            },
          ),
        },
        {
          'id': 'demo-paper',
          'title': 'Fracciones · prueba 1',
          'modality': 'paper',
          'questionCount': 4,
          'status': 'pending',
          'demo': true,
          'isScreenLocked': true,
        },
      ],
      'scans': [],
      'outbox': [],
      'localCaptures': [],
      'vault': {},
    };
  }
}
