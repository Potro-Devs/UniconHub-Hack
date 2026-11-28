import 'dart:io';
import 'dart:ui' as ui;

import 'package:axi_app/core/brand.dart';
import 'package:axi_app/data/axi_store.dart';
import 'package:axi_app/features/profile_screen.dart';
import 'package:axi_app/ui/access_screen.dart';
import 'package:axi_app/ui/admin_screens.dart';
import 'package:axi_app/ui/student_screens.dart';
import 'package:axi_app/ui/teacher_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final body = FontLoader('Atkinson')
      ..addFont(rootBundle.load('assets/fonts/Atkinson-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Atkinson-Bold.ttf'));
    final heading = FontLoader('Baloo2')
      ..addFont(rootBundle.load('assets/fonts/Baloo2.ttf'));
    await body.load();
    await heading.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<AxiStore> store() async {
    final value = AxiStore(database: MemoryDatabase());
    value.ready = true; // Startup persistence and timers are tested separately.
    addTearDown(value.dispose);
    return value;
  }

  Future<GlobalKey> mount(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Atkinson',
            scaffoldBackgroundColor: AxiColors.bg,
            colorScheme: ColorScheme.fromSeed(seedColor: AxiColors.primary),
          ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return key;
  }

  Future<void> snapshot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('test/artifacts')..createSync(recursive: true);
      await File('${dir.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> tab(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'sin overflow en $name a 390 px',
    );
  }

  testWidgets('acceso conserva el diseño móvil del archivo entregado', (
    tester,
  ) async {
    final s = await store();
    final key = await mount(tester, AccessScreen(store: s));
    expect(find.textContaining('Aprender es una'), findsOneWidget);
    await snapshot(tester, key, '01-acceso');
    expect(s.role, 'access');
  });

  testWidgets(
    'docente recorre las cinco pestañas y conserva Papel sin desbordar',
    (tester) async {
      final s = await store();
      await s.setRole('teacher');
      final key = await mount(
        tester,
        TeacherScreen(store: s, onScan: () {}, onProfile: () {}),
      );
      for (final name in ['Mapa', 'Temario', 'Papel']) {
        await tab(tester, name);
      }
      expect(find.text('Capturar hojas'), findsOneWidget);
      await snapshot(tester, key, '03-docente-papel');
      await tab(tester, 'Más');
      await tab(tester, 'Grupos');
    },
  );

  testWidgets('dirección recorre sus cuatro vistas y guarda captura de panel', (
    tester,
  ) async {
    final s = await store();
    await s.setRole('director');
    final key = await mount(tester, AdminScreen(store: s));
    await snapshot(tester, key, '02-direccion');
    for (final name in ['Docentes', 'Promover', 'Traslados', 'Panel']) {
      await tab(tester, name);
    }
  });

  testWidgets('alumno recorre cinco pestañas y abre una lección sin internet', (
    tester,
  ) async {
    final s = await store();
    await s.chooseStudent(s.students.first);
    final key = await mount(tester, StudentScreen(store: s));
    for (final name in ['Lecciones', 'Juegos', 'Progreso', 'Logros']) {
      await tab(tester, name);
    }
    expect(find.text('Mis logros'), findsOneWidget);
    await snapshot(tester, key, '04-alumno-logros');
    await tab(tester, 'Lecciones');
    await tester.tap(find.text('Fracciones').first);
    await tester.pumpAndSettle();
    expect(find.text('Un entero'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'perfil docente expone APK y paquetes locales sin requerir conexión',
    (tester) async {
      final s = await store();
      await s.setRole('teacher');
      await mount(tester, ProfileScreen(store: s));
      expect(find.text('Descargar versión alumno'), findsOneWidget);
      expect(find.text('Compartir APK sin internet'), findsOneWidget);
      expect(s.online, false);
    },
  );

  testWidgets('pestañas alumno y docente también caben a 360 px', (
    tester,
  ) async {
    final s = await store();
    await s.setRole('teacher');
    await mount(
      tester,
      TeacherScreen(store: s, onScan: () {}, onProfile: () {}),
    );
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    for (final name in ['Mapa', 'Temario', 'Papel', 'Más']) {
      await tab(tester, name);
    }
    await s.chooseStudent(s.students.first);
    await mount(tester, StudentScreen(store: s));
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    for (final name in ['Lecciones', 'Juegos', 'Progreso', 'Logros']) {
      await tab(tester, name);
    }
  });

  testWidgets(
    'el juego de fracciones responde a las partes y guarda el reto sin red',
    (tester) async {
      final s = await store();
      await s.chooseStudent(s.students.first);
      await mount(tester, StudentScreen(store: s));
      final semantics = tester.ensureSemantics();
      await tab(tester, 'Juegos');
      await tester.tap(find.text('Pinta fracciones'));
      await tester.pumpAndSettle();
      expect(find.text('Pinta 3 de 4 partes'), findsOneWidget);
      for (var i = 1; i <= 3; i++) {
        final cell = find.bySemanticsLabel('Parte $i de 4');
        await tester.ensureVisible(cell);
        await tester.tap(cell);
        await tester.pumpAndSettle();
      }
      expect(s.data['studentGame']['cells'].where((v) => v == true).length, 3);
      await tester.ensureVisible(find.text('Comprobar'));
      await tester.tap(find.text('Comprobar'));
      await tester.pumpAndSettle();
      expect(find.text('Siguiente reto →'), findsOneWidget);
      await tester.ensureVisible(find.text('Siguiente reto →'));
      await tester.tap(find.text('Siguiente reto →'));
      await tester.pumpAndSettle();
      expect(find.text('Pinta 1 de 2 partes'), findsOneWidget);
      expect(s.data['studentGame']['round'], 1);
      expect(s.online, false);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
