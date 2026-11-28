import 'dart:async';
import 'dart:convert';

import 'package:axi_app/data/axi_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

import 'package:axi_app/core/brand.dart';

void main() {
  test('el porcentaje mostrado no cruza los límites de 25 por redondeo', () {
    expect(formatMasteryPercentage(24.99), '24.99');
    expect(formatMasteryPercentage(74.99), '74.99');
    expect(formatMasteryPercentage(49.999), '49.99');
    expect(formatMasteryPercentage(75), '75');
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'axi.mobile.token': 'token',
    }),
  );

  Future<MemoryDatabase> account() async {
    final db = MemoryDatabase();
    await db.write(
      AxiStore.seed()
        ..['demo'] = false
        ..['role'] = 'student'
        ..['studentId'] = 7
        ..['owner'] = 'school:student:7'
        ..['activeQuestions'] = [
          for (var i = 1; i <= 2; i++)
            {
              'id': i + 30,
              'position': i,
              'options': [
                {'id': i + 90, 'label': 'A'},
              ],
            },
        ],
    );
    return db;
  }

  test('un envío que termina después de cerrar sesión no contamina la cuenta nueva', () async {
    final started = Completer<void>(), response = Completer<http.Response>();
    final store = AxiStore(
      database: await account(),
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health')) {
          return http.Response('{"data":{}}', 200);
        }
        started.complete();
        return response.future;
      }),
    );
    await store.init();
    await store.saveStudentAnswer(4, 1, 'A', 0);
    final delivery = store.sync();
    await started.future;
    await store.logout();
    await store.setRole('teacher');
    response.complete(http.Response('{"data":{"saved":true}}', 200));
    await delivery;
    expect(store.isDemo, true);
    expect(store.outbox, isEmpty);
    expect(store.data['studentAnswers'], isNull);
    expect((store.data['vault'] as Map).values.single['outbox'], hasLength(1));
    store.dispose();
  });

  test('una respuesta creada mientras otro envío espera no se pierde al confirmar el primero', () async {
    final started = Completer<void>(), response = Completer<http.Response>();
    final store = AxiStore(
      database: await account(),
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health')) {
          return http.Response('{"data":{}}', 200);
        }
        expect(r.headers['idempotency-key'], isNotEmpty);
        started.complete();
        return response.future;
      }),
    );
    await store.init();
    await store.saveStudentAnswer(4, 1, 'A', 0);
    final delivery = store.sync();
    await started.future;
    await store.saveStudentAnswer(4, 2, 'A', 0);
    response.complete(http.Response('{"data":{}}', 200));
    await delivery;
    expect(store.outbox, hasLength(1));
    expect(store.outbox.single['body']['questionId'], 32);
    store.dispose();
  });

  test(
    'un conflicto queda visible sin bloquear las entregas de otras actividades',
    () async {
      final db = await account();
      final store = AxiStore(
        database: db,
        client: MockClient((r) async {
          if (r.url.path.endsWith('/health')) {
            return http.Response('{"data":{}}', 200);
          }
          final q = jsonDecode(r.body)['questionId'];
          return q == 31
              ? http.Response(
                  '{"error":{"code":"ALREADY_ANSWERED","message":"Revisa la respuesta existente."}}',
                  409,
                )
              : http.Response('{"data":{}}', 200);
        }),
      );
      await store.init();
      await store.saveStudentAnswer(4, 1, 'A', 0);
      await store.saveStudentAnswer(5, 2, 'A', 0);
      await store.sync();
      expect(store.outbox, hasLength(1));
      expect(store.outbox.single['blocked'], true);
      await store.resolveOperation(store.outbox.single['id'], retry: false);
      expect(store.outbox, isEmpty);
      expect(store.data['studentAnswers'], hasLength(2));
      store.dispose();
    },
  );

  test(
    'el mismo ID de usuario en dos servidores no comparte caché ni pendientes',
    () async {
      final store = AxiStore(
        database: MemoryDatabase(),
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/login')) {
            return http.Response(
              '{"data":{"token":"token","user":{"id":1,"schoolId":1,"role":"teacher"}}}',
              200,
            );
          }
          return http.Response('{"data":[]}', 200);
        }),
      );
      await store.init();
      await store.setValue('apiBase', 'https://school-one.example/api/v1');
      await store.signIn('a@example.test', 'password');
      await store.setValue('studentAnswers', {'private': 'first-school'});
      final firstOwner = store.data['owner'];
      await store.setValue('apiBase', 'https://school-two.example/api/v1');
      await store.signIn('a@example.test', 'password');
      expect(store.data['owner'], isNot(firstOwner));
      expect(store.data['studentAnswers'], isNull);
      store.dispose();
    },
  );

  test(
    'un código de grupo real no activa la selección local de demostración',
    () async {
      var selected = false;
      final store = AxiStore(
        database: MemoryDatabase(),
        client: MockClient((r) async {
          if (r.url.path.endsWith('/student-join')) {
            return http.Response(
              '{"data":{"group":{"id":1},"students":[{"id":7,"displayName":"Prueba P."}]}}',
              200,
            );
          }
          selected = true;
          return http.Response(
            '{"data":{"step":"verify","imageCount":2}}',
            200,
          );
        }),
      );
      await store.init();
      await store.joinGroup('REAL3A');
      final selection = await store.selectStudent(store.students.single);
      expect(store.isDemo, false);
      expect(selected, true);
      expect(selection['imageCount'], 2);
      expect(store.data['studentJoined'], false);
      store.dispose();
    },
  );
}
