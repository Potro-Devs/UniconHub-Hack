import 'dart:convert';
import 'dart:typed_data';

import 'package:axi_app/data/axi_store.dart';
import 'package:axi_app/features/scan_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'respuestas, apoyo y capturas sobreviven al reinicio sin conexión',
    () async {
      final db = MemoryDatabase();
      var store = AxiStore(database: db);
      await store.init();
      await store.chooseStudent(store.students.first);
      await store.saveStudentAnswer('local-practice', 1, 'C', 2);
      await store.savePaperCapture(
        3,
        ['A', null, 'B', 'C'],
        true,
        assignmentId: 'demo-paper',
      );
      await store.setValue('lessonsCompleted', ['fractions']);
      store.dispose();
      store = AxiStore(database: db);
      await store.init();
      expect(store.data['studentAnswers']['local-practice:1']['hintLevel'], 2);
      expect(store.data['localCaptures'].single['supportUsed'], true);
      expect(store.data['localCaptures'].single['answers'], [
        'A',
        null,
        'B',
        'C',
      ]);
      expect(store.data['lessonsCompleted'], ['fractions']);
      expect(store.online, false);
      store.dispose();
    },
  );

  test(
    'al cambiar alumno no se mezclan sus respuestas, pistas o logros',
    () async {
      final store = AxiStore(database: MemoryDatabase());
      await store.init();
      final ana = store.students[0], bea = store.students[1];
      await store.chooseStudent(ana);
      await store.setValue('studentAnswerDrafts', {'question-0': 'A'});
      await store.setValue('studentHints', {'question-0': 3});
      await store.setValue('gamesCompleted', ['fractions']);
      await store.chooseStudent(bea);
      expect(store.data['studentAnswerDrafts'], isNull);
      expect(store.data['studentHints'], isNull);
      expect(store.data['gamesCompleted'], isNull);
      await store.setValue('studentAnswerDrafts', {'question-0': 'B'});
      await store.chooseStudent(ana);
      expect(store.data['studentAnswerDrafts'], {'question-0': 'A'});
      expect(store.data['studentHints'], {'question-0': 3});
      expect(store.data['gamesCompleted'], ['fractions']);
      store.dispose();
    },
  );

  test(
    'una prueba en papel permanece bloqueada en el portal del alumno',
    () async {
      final store = AxiStore(database: MemoryDatabase());
      await store.init();
      await expectLater(
        store.openAssignment({'id': 7, 'modality': 'paper'}),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'code', 'SCREEN_LOCKED'),
        ),
      );
      expect(store.data['activeQuestions'], isNull);
      store.dispose();
    },
  );

  test(
    'la cola conserva una entrega fallida y solo se elimina tras éxito remoto',
    () async {
      final db = MemoryDatabase();
      final initial = AxiStore.seed()
        ..['demo'] = false
        ..['role'] = 'student'
        ..['owner'] = 'student:7'
        ..['studentId'] = 7;
      initial['activeQuestions'] = [
        {
          'id': 33,
          'position': 1,
          'options': [
            {'id': 91, 'label': 'B'},
          ],
        },
      ];
      await db.write(initial);
      FlutterSecureStorage.setMockInitialValues({
        'axi.mobile.token': 'test-token',
      });
      final attempted = <http.Request>[];
      var store = AxiStore(
        database: db,
        client: MockClient((request) async {
          attempted.add(request);
          if (request.url.path.endsWith('/health')) {
            return http.Response('{"data":{"status":"ok"}}', 200);
          }
          throw http.ClientException('network interrupted');
        }),
      );
      await store.init();
      await store.saveStudentAnswer(4, 1, 'B', 0);
      await store.saveStudentAnswer(4, 1, 'B', 0);
      expect(
        store.outbox,
        hasLength(1),
        reason: 'el reintento local mantiene una identidad estable',
      );
      await store.sync();
      expect(store.outbox, hasLength(1));
      expect(store.outbox.single['error'], isNotNull);
      expect(store.data['studentAnswers']['4:1']['optionLabel'], 'B');
      store.dispose();
      var delivered = false;
      store = AxiStore(
        database: db,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/health')) {
            return http.Response('{"data":{}}', 200);
          }
          expect(request.headers['authorization'], 'Bearer test-token');
          expect(jsonDecode(request.body), {
            'questionId': 33,
            'selectedOptionId': 91,
          });
          delivered = true;
          return http.Response('{"data":{"saved":true}}', 200);
        }),
      );
      await store.init();
      await store.sync();
      expect(delivered, true);
      expect(store.outbox, isEmpty);
      expect(attempted.where((r) => r.method == 'POST'), hasLength(1));
      store.dispose();
    },
  );

  test('el cliente envía solo el recorte y ordinales a la API escolar, nunca nombres', () async {
    final db = MemoryDatabase();
    await db.write(
      AxiStore.seed()
        ..['demo'] = false
        ..['role'] = 'teacher'
        ..['owner'] = 'teacher:9',
    );
    FlutterSecureStorage.setMockInitialValues({
      'axi.mobile.token': 'test-token',
    });
    Map<String, dynamic>? sent;
    final store = AxiStore(
      database: db,
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/mobile/scans/read');
        sent = Map<String, dynamic>.from(jsonDecode(request.body));
        expect(request.headers.containsKey('x-api-key'), false);
        return http.Response(
          '{"data":{"answers":[{"position":1,"optionLabel":"A","confidence":0.8}],"warnings":[]}}',
          200,
        );
      }),
    );
    await store.init();
    await store.queueScan(
      crop: Uint8List.fromList([0xff, 0xd8, 0xff]),
      assignmentId: 81,
      studentId: 999,
      questionCount: 1,
    );
    await store.processScan(store.scans.single['id']);
    expect(sent!.keys.toSet(), {
      'imageBase64',
      'mimeType',
      'questionCount',
      'anonymousCropConfirmed',
    });
    expect(sent!['anonymousCropConfirmed'], true);
    expect(store.scans.single['status'], 'needs_review');
    expect(
      store.data['localCaptures'],
      isEmpty,
      reason: 'la lectura no confirma ni califica por sí sola',
    );
    store.dispose();
  });

  test('el recorte JPEG excluye la cabecera y elimina metadatos EXIF', () {
    final source = img.Image(width: 100, height: 100);
    img.fillRect(
      source,
      x1: 0,
      y1: 0,
      x2: 99,
      y2: 39,
      color: img.ColorRgb8(255, 0, 0),
    );
    img.fillRect(
      source,
      x1: 0,
      y1: 40,
      x2: 99,
      y2: 99,
      color: img.ColorRgb8(0, 255, 0),
    );
    source.exif.imageIfd.make = 'PRIVATE-STUDENT-NAME';
    final encoded = Uint8List.fromList(img.encodeJpg(source));
    expect(img.decodeJpg(encoded)!.exif.imageIfd.make, 'PRIVATE-STUDENT-NAME');
    final result = anonymousCrop({
      'bytes': encoded,
      'rect': [0.0, 0.5, 1.0, 0.5],
    });
    final crop = img.decodeJpg(result)!;
    expect(crop.width, 100);
    expect(crop.height, 50);
    expect(crop.exif.isEmpty, true);
    final pixel = crop.getPixel(50, 25);
    expect(pixel.g, greaterThan(220));
    expect(pixel.r, lessThan(30));
    expect(
      latin1
          .decode(result, allowInvalid: true)
          .contains('PRIVATE-STUDENT-NAME'),
      false,
    );
  });

  test('el login real descarga alumnos y analítica por sus rutas públicas sin mezclar demo', () async {
    final paths = <String>[];
    final db = MemoryDatabase();
    final store = AxiStore(
      database: db,
      client: MockClient((request) async {
        final path = request.url.path.replaceFirst('/api/v1', '');
        paths.add(path);
        final dynamic result = switch (path) {
          '/auth/login' => {
            'token': 'school-token',
            'user': {
              'id': 9,
              'role': 'teacher',
              'fullName': 'Docente de prueba',
            },
          },
          '/groups' => [
            {'id': 8, 'joinCode': 'REAL3A', 'grade': 3, 'section': 'A'},
          ],
          '/groups/8' => {
            'id': 8,
            'joinCode': 'REAL3A',
            'grade': 3,
            'section': 'A',
          },
          '/groups/8/students' => [
            {
              'id': 777,
              'fullName': 'Persona ficticia de prueba',
              'initials': 'PF',
            },
          ],
          '/assessments/groups/8/assignments' => [],
          '/curriculum/groups/8' => {'contents': []},
          '/analytics/groups/8' => {
            'students': [],
            'skills': [],
            'summary': {'studentCount': 1},
          },
          _ => null,
        };
        if (result == null) {
          return http.Response(
            '{"error":{"code":"NOT_FOUND","message":"Ruta inválida"}}',
            404,
          );
        }
        return http.Response(jsonEncode({'data': result}), 200);
      }),
    );
    await store.init();
    expect(await store.signIn('test@example.test', 'test-password'), true);
    expect(store.isDemo, false);
    expect(store.groupCode, 'REAL3A');
    expect(store.students, hasLength(1));
    expect(store.students.single['id'], 777);
    expect(paths, containsAll(['/groups/8/students', '/analytics/groups/8']));
    expect(store.data['analytics']['summary']['studentCount'], 1);
    expect(
      db.payload!.contains('school-token'),
      false,
      reason: 'el token no se guarda en SQLite sin cifrar',
    );
    store.dispose();
  });
}
