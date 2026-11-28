/// A transferred file contains learning material, never credentials, answer keys
/// or school rosters. Treat its content as untrusted input.
Map<String, dynamic> validateLearningPack(Map<String, dynamic> pack) {
  Never invalid() =>
      throw const FormatException('El paquete de actividades no es válido.');
  String text(dynamic value, int max) {
    if (value is! String || value.isEmpty || value.length > max) invalid();
    return value;
  }

  if (pack['format'] != 'axi-learning-pack-v1' ||
      pack['assignments'] is! List ||
      !RegExp(r'^[A-Z0-9]{6}$').hasMatch('${pack['groupCode']}')) {
    invalid();
  }
  final list = pack['assignments'] as List;
  if (list.isEmpty || list.length > 100) invalid();
  final assignments = <Map<String, dynamic>>[];
  for (final entry in list) {
    if (entry is! Map ||
        !['screen', 'paper'].contains(entry['modality']) ||
        entry['questions'] is! List) {
      invalid();
    }
    final questions = entry['questions'] as List;
    if (questions.length > 100) invalid();
    final normalized = <Map<String, dynamic>>[];
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      if (q is! Map ||
          q['options'] is! List ||
          (q['options'] as List).length < 2 ||
          (q['options'] as List).length > 4) {
        invalid();
      }
      final options = <Map<String, dynamic>>[], labels = <String>{};
      for (final option in q['options']) {
        if (option is! Map ||
            !['A', 'B', 'C', 'D'].contains(option['label']) ||
            !labels.add('${option['label']}')) {
          invalid();
        }
        options.add({
          'id': option['id'],
          'label': option['label'],
          'text': text(option['text'], 160),
        });
      }
      final hints = q['hints'] is List
          ? (q['hints'] as List).take(3).map((h) => text(h, 400)).toList()
          : <String>[];
      Map<String, dynamic>? visual;
      final v = q['visual'];
      if (v is Map) {
        final p = v['parts'], s = v['shaded'];
        if (p is! int || s is! int || p < 2 || p > 12 || s < 0 || s > p) {
          invalid();
        }
        final theme = v['theme'] ?? 'plain';
        if (!(v['type'] == 'fraction_bar' &&
                ['plain', 'chocolate'].contains(theme)) &&
            !(v['type'] == 'fraction_circle' &&
                ['pizza', 'pastel'].contains(theme))) {
          invalid();
        }
        visual = {'type': v['type'], 'theme': theme, 'parts': p, 'shaded': s};
      }
      normalized.add({
        'id': q['id'],
        'position': i + 1,
        'prompt': text(q['prompt'] ?? q['stem'], 1200),
        'options': options,
        'hints': hints,
        'visual': ?visual,
      });
    }
    assignments.add({
      'id': '${entry['id']}',
      'title': text(entry['title'], 120),
      'modality': entry['modality'],
      'questionCount': normalized.length,
      'questions': normalized,
      'isScreenLocked': entry['modality'] == 'paper',
      'status': 'pending',
    });
  }
  final learners = <Map<String, dynamic>>[];
  if (pack['learners'] is List) {
    if ((pack['learners'] as List).length > 100) invalid();
    for (final learner in pack['learners']) {
      if (learner is! Map) invalid();
      final alias = text(learner['alias'], 40);
      learners.add({
        'id': text(learner['id'], 80),
        'name': alias,
        'displayName': alias,
        'initials': 'AL',
        'avatarColor': '#ECE8FF',
      });
    }
  }
  return {
    'format': pack['format'],
    'packId': text(pack['packId'] ?? 'local', 80),
    'groupCode': pack['groupCode'],
    'assignments': assignments,
    'students': learners,
  };
}
