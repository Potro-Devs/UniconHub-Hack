import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/brand.dart';
import 'data/axi_store.dart';
import 'ui/splash.dart';

final appNavigator = GlobalKey<NavigatorState>();

class AxiApp extends StatefulWidget {
  const AxiApp({
    super.key,
    this.studentOnly = false,
    required this.homeBuilder,
    this.store,
  });
  final bool studentOnly;
  final Widget Function(AxiStore) homeBuilder;
  final AxiStore? store;
  @override
  State<AxiApp> createState() => _AxiAppState();
}

class _AxiAppState extends State<AxiApp> with WidgetsBindingObserver {
  late final AxiStore store;
  String? failure;
  bool splashDone = false;
  @override
  void initState() {
    super.initState();
    // Pantalla completa: la app dibuja detrás de las barras del sistema (transparentes).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
    );
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => splashDone = true);
    });
    WidgetsBinding.instance.addObserver(this);
    store = widget.store ?? AxiStore(studentOnly: widget.studentOnly);
    store.init().catchError((Object e) {
      if (mounted) {
        setState(
          () => failure = 'No se pudo abrir el almacenamiento local. $e',
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.store == null) store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: appNavigator,
    title: widget.studentOnly ? '$appName · Alumno' : appName,
    debugShowCheckedModeBanner: false,
    locale: const Locale('es', 'MX'),
    supportedLocales: const [Locale('es', 'MX')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Atkinson',
      scaffoldBackgroundColor: AxiColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AxiColors.primary,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AxiColors.ink,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AxiColors.border),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AxiColors.lilac,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    ),
    home: AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (failure != null) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(failure!),
              ),
            ),
          );
        }
        if (!store.ready || !splashDone) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            ),
            child: AxiSplash(
              subtitle: widget.studentOnly
                  ? '¡Hola! Vamos a aprender'
                  : 'Diagnóstico que acompaña',
            ),
          );
        }
        return ColoredBox(
          color: AxiColors.bg,
          child: Column(
          children: [
            if (store.role != 'access')
              Material(
                // El color del aviso también pinta detrás de la barra de estado.
                color: store.isDemo ? AxiColors.cream : AxiColors.lilac,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          store.online
                              ? Icons.cloud_done_outlined
                              : Icons.offline_bolt_outlined,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.isDemo
                                ? store.data['localPackMode'] == true
                                      ? 'Actividades locales · respuestas guardadas para tu docente'
                                      : 'Demostración · datos ficticios guardados en este teléfono'
                                : '${store.online ? 'Conexión con la escuela' : 'Sin conexión · guardado en este teléfono'}${store.pendingCount > 0 ? ' · ${store.pendingCount} pendientes' : ''}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        if (!store.isDemo)
                          IconButton(
                            tooltip: 'Sincronizar',
                            constraints: const BoxConstraints(
                              minHeight: 44,
                              minWidth: 44,
                            ),
                            onPressed: store.syncing ? null : store.sync,
                            icon: const Icon(Icons.sync, size: 19),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              // El aviso ya consumió el margen superior: evita duplicarlo en la pantalla.
              child: MediaQuery.removePadding(
                context: context,
                removeTop: store.role != 'access',
                child: widget.homeBuilder(store),
              ),
            ),
          ],
          ),
        );
      },
    ),
  );
}
