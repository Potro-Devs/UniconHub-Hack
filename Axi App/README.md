# Axi App — Flutter

Aplicación Android nativa recreada a partir de `Diseño app móvil AXI.zip`. El código está separado del frontend web existente. Las tipografías Baloo 2 y Atkinson Hyperlegible, los iconos y la mascota se incluyen en la app; no se descargan al abrirla.

## Instalar y compartir

Los archivos compilados están en `dist/`:

- `Axi-Docente.apk`: acceso del personal, paneles, papel, cámara y distribución.
- `Axi-Alumno.apk`: entrada independiente, lecciones, ejercicios, juegos, progreso y logros. Sin pantallas administrativas ni claves de IA.
- `SHA256SUMS.txt`: huellas de ambos APK.

Instala el APK docente en Android 7 o posterior. En el avatar de la docente abre **Perfil docente → Axi para tus alumnos**. **Descargar versión alumno** guarda el APK mediante el selector de archivos de Android. **Compartir APK sin internet** abre el envío de archivos para Bluetooth, Quick Share u otra aplicación instalada. El APK alumno está incluido únicamente en el flavor docente: no necesita descargarse de un servidor y no se incluye recursivamente en sí mismo.

Android solicitará permiso para instalar aplicaciones desde la fuente elegida. Compartir el APK instala la aplicación, pero no equivale a inscribir un alumno en una escuela ni a descargar sus tareas.

## Funciona sin internet

- Android guarda estado, respuestas, pistas utilizadas, capturas y entregas pendientes en SQLite privado, con WAL y transacciones. La sesión se guarda con Flutter Secure Storage; no se introduce en los paquetes compartidos. Se desactivan las copias automáticas del sistema de Android para la app.
- Las lecciones, los tres juegos y la práctica incorporada funcionan desde la primera instalación. Su contenido procede de la maqueta y requiere validación docente.
- Una evaluación real debe abrirse con conexión al servidor al menos una vez. Después puede responderse desde la caché. Las pruebas en papel siguen bloqueadas en pantalla.
- El perfil docente permite compartir un archivo `.axi` con actividades ya descargadas y tarjetas anónimas. La docente asigna el número de tarjeta a cada alumno; los nombres completos y la relación privada con el padrón no viajan en el paquete.
- El alumno importa el paquete desde el acceso o su avatar, introduce el código del grupo y conserva respuestas localmente. Puede devolver un archivo de respuestas por Bluetooth o USB. La docente puede recibirlo y revisar sus respuestas en el perfil. Los archivos externos no modifican automáticamente el historial oficial.
- La cola se intenta enviar al recuperar la app y periódicamente mientras está abierta. No se promete sincronización en segundo plano cuando Android haya cerrado la aplicación. Se preservan errores y conflictos para revisarlos sin sustituir datos existentes.
- Los reintentos HTTP usan `Idempotency-Key` y recibos persistentes del servidor para evitar duplicar una captura si se perdió la respuesta de red. El recibo se guarda después de la operación: una caída del proceso entre ambos pasos conserva una ventana de duplicidad. Cambiar de cuenta o servidor no mezcla sus datos.

## Escanear con Gemini

**Docente → Papel → Escanear hoja**:

1. Elige prueba y alumno. La identificación se conserva localmente.
2. Fotografía la hoja o elige una imagen.
3. Arrastra el recorte para dejar exclusivamente las respuestas, sin nombre, folio ni encabezado. Confirma esa revisión.
4. Se reencodifica el recorte en JPEG sin EXIF y se guarda localmente. La fotografía completa no entra en la cola ni en la solicitud al proveedor.
5. Con conexión, Gemini propone A/B/C/D o sin respuesta y confianza por reactivo. La docente revisa cada respuesta y la casilla de tarjetas de pistas antes de confirmar.
6. El guardado definitivo usa las reglas del servidor: apoyo separado de autonomía, historial y bloqueo papel/pantalla. Confirmar localmente no equivale a haber sincronizado.

La captura manual sigue disponible sin cámara o sin IA. Gemini necesita internet; el escaneo local y la espera en cola no. La app no contiene la clave de Gemini.

En el `.env` ignorado de la raíz del monorepo:

```dotenv
GEMINI_API_KEY=tu_clave_privada
GEMINI_MODEL=gemini-4-hydrogen
```

El endpoint es `POST /api/v1/mobile/scans/read`; contrato en `../docs/mobile-scans-api.md`. Las pruebas automatizadas usan un proveedor simulado y no necesitan una clave real. La lectura es provisional y requiere revisión docente.

Ejecuta las migraciones y arranca el backend existente desde la raíz del repositorio:

```powershell
npm run migrate
npm run dev:backend
```

Configura el servidor HTTPS de la escuela en el perfil docente. El valor inicial `http://10.0.2.2:3000/api/v1` sirve para el emulador Android. El script de compilación detecta una IP privada de esta PC para el piloto o acepta `-ApiBase 'https://servidor/api/v1'`. Para HTTP agrega una excepción solo para esa IP privada exacta, además de localhost y el emulador; nunca habilita HTTP global. Si cambia la IP HTTP, recompila con `-ApiBase 'http://192.168.1.20:3000/api/v1'`. HTTP en la red del plantel no cifra las credenciales ni los datos; usa HTTPS para datos reales y servidores públicos.

## Desarrollar y compilar

Se utilizó Flutter 3.47.9 / Dart 3.13.7 y el SDK Android instalado. En este equipo Flutter está en `C:\src\flutter\bin\flutter.bat` y Java en Android Studio `jbr`.

```powershell
cd 'Axi App'
flutter pub get
flutter run --flavor teacher -t lib/main.dart
flutter run --flavor student -t lib/main_student.dart
flutter analyze
flutter test
```

Compilación reproducible de los dos APK:

```powershell
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
.\tool\Initialize-Signing.ps1
.\tool\Build-Apk.ps1
```

La firma local y sus contraseñas están ignoradas en Git: `android/key.properties` y `android/keystore/`. Respalda ambos de forma privada: las actualizaciones de una instalación necesitan la misma firma y un número de versión mayor en `pubspec.yaml`. Nunca publiques esas claves ni `.env`. Los APK generados y el APK incorporado al docente tampoco se versionan.

Pendiente de validación en teléfono físico: cámara, compartición/instalación del APK alumno y ciclo completo sin conexión → sincronización. Los ejercicios incorporados requieren validación docente antes de usarse como contenido curricular definitivo.

Para verificar la UI en navegador, usa `flutter run -d edge -t lib/main.dart`; Android es el destino de distribución. La vista web utiliza almacenamiento local del navegador en lugar de SQLite. Las capturas de referencia verificadas están en `test/artifacts/`.

## Alcance de los datos de demostración

Los accesos demo conservan los nombres y cifras ficticias del diseño. Un inicio de sesión real usa datos de la API o estados vacíos, nunca los agrega como resultados reales. El perfil del alumno mantiene sus pistas y respuestas separadas al compartir un dispositivo. Dirección usa los agregados de la escuela disponibles en la API. Promociones, traslados y supervisor sin endpoint compatible permanecen identificados como demostración o sin datos; no modifican historiales reales.
