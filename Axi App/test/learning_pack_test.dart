import 'dart:convert';

import 'package:axi_app/data/axi_store.dart';
import 'package:axi_app/data/learning_pack.dart';
import 'package:axi_app/widgets/question_visual.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('el paquete comparte actividades y tarjetas anónimas, nunca el padrón o claves', () async {
    final teacher = AxiStore(database: MemoryDatabase());
    await teacher.init();
    final pack = await teacher.createLearningPack();
    final wire = jsonEncode(pack);
    expect(pack['learners'], hasLength(45));
    expect(wire.contains('Ramírez'), false);
    expect(wire.contains('lastNames'), false);
    expect(wire.contains('internal_folio'), false);
    expect(wire.contains('isCorrect'), false);
    expect(wire.contains('ApiKey'), false);
    final normalized = validateLearningPack(pack);
    expect(normalized['assignments'].first['questions'], hasLength(4));
    teacher.dispose();
  });
  test('un alumno instala y abre un paquete transferido sin conectarse al servidor', () async {
    final teacher = AxiStore(database: MemoryDatabase());
    await teacher.init();
    final pack = await teacher.createLearningPack();
    teacher.dispose();
    final db = MemoryDatabase();
    final student = AxiStore(database: db, studentOnly: true);
    await student.init();
    await student.installLearningPack(pack);
    await student.joinGroup('MAPA3A');
    expect(student.students.first['displayName'], 'Tarjeta 01');
    await student.chooseStudent(student.students.first);
    final questions = await student.openAssignment(student.assignments.first);
    expect(questions, hasLength(4));
    expect(student.online, false);
    await student.saveStudentAnswer(student.assignments.first['id'], 1, 'B', 1);
    expect(student.data['studentAnswers'], hasLength(1));
    expect(student.outbox, isEmpty);
    student.dispose();
  });
  test('un paquete malformado no introduce imágenes ni opciones fuera del contrato', () {
    expect(
      () => validateLearningPack({
        'format': 'axi-learning-pack-v1',
        'groupCode': 'MAPA3A',
        'assignments': [
          {
            'id': 1,
            'title': 'Prueba',
            'modality': 'screen',
            'questions': [
              {
                'prompt': 'Texto',
                'options': [
                  {'label': 'E', 'text': 'Respuesta'},
                ],
              },
            ],
          },
        ],
      }),
      throwsFormatException,
    );
  });
  testWidgets(
    'los tres temas de comida se dibujan y describen sin cambiar la fracción',
    (tester) async {
      for (final visual in [
        {'type': 'fraction_circle', 'theme': 'pizza', 'parts': 8, 'shaded': 2},
        {'type': 'fraction_circle', 'theme': 'pastel', 'parts': 4, 'shaded': 1},
        {'type': 'fraction_bar', 'theme': 'chocolate', 'parts': 6, 'shaded': 3},
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: QuestionVisual(visual: visual)),
          ),
        );
        expect(find.byType(CustomPaint), findsWidgets);
        expect(tester.takeException(), isNull);
        expect(describeQuestionVisual(visual), contains('${visual['parts']}'));
      }
    },
  );
}
