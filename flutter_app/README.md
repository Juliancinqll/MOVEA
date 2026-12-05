# Movea — App Flutter

Plataforma de cursos de danza con Firebase Authentication (correo y Google), Firestore y videos de YouTube.
Incluye catálogo, módulos, clases, biblioteca, progreso, perfil y administración.
Las inscripciones se habilitan manualmente.

**Empieza por [FIREBASE_SETUP.md](FIREBASE_SETUP.md):** configuración de consola,
reglas, primer administrador, videos, carga de ejemplos y pruebas con alumnos.

## Ejecutar

Entorno de desarrollo: Flutter 3.47.9 y Dart 3.13.7.
Usa las dependencias fijadas en el lockfile.

```bash
cd flutter_app
flutter pub get
flutter run -d chrome --web-port=5000
```

En Git Bash, si Flutter no está en el PATH:

```bash
export PATH="/c/Users/plorenzo/flutter/bin:$PATH"
flutter.bat run -d chrome --web-port=5000
```

El proyecto Firebase es `movea-server`. No requiere claves privadas de servicio.
La compilación web es la comprobación de entrega. Android e iOS deben probarse
por separado en sus respectivos entornos antes de distribuirlos.

## Flujo del MVP

1. El alumno se registra y explora los cursos publicados.
2. Agrega cursos o paquetes al carrito (panel lateral o página `/cart`) y pulsa **Pagar**.
3. La compra es **simulada**: no hay cobro real. Se habilita el acceso al instante y queda registrada en el historial del perfil.
4. El alumno reproduce las clases y guarda su avance. Administración puede retirar o habilitar accesos en **Alumnos y accesos**.

Las cuentas demo pertenecen solo a las pruebas; no sirven para entrar en Firebase.

## Roles y datos

- Visitante: catálogo publicado y muestras gratuitas.
- Alumno: perfil propio, solicitudes, inscripciones propias y progreso autorizado.
- Administrador: catálogo completo, borradores, alumnos y concesión/revocación de accesos.
- El primer administrador se asigna en la consola editando `users/{uid}.role`.
- Los clientes no pueden elevar roles, inventar pagos ni otorgarse inscripciones.
- Los enlaces de pago se separan del temario en `lesson_videos`.
- Las reglas de Firestore son las que autorizan las operaciones.

## Videos e imágenes

Las clases aceptan YouTube, Google Drive y archivos HTTPS directos (`.mp4`, `.webm`, `.m3u8`).
Con Drive, el archivo debe estar compartido como «Cualquier persona con el enlace». La app
intenta primero la descarga directa con su propio reproductor (sin marca de Drive, con
reanudación y fin de clase). Si Drive no la entrega como video, en web recurre a la vista
previa incrustada de Drive, que no informa de la posición ni del final: ahí la clase se marca
automáticamente tras su duración registrada más 5 segundos desde que carga el reproductor.
Es una estimación: sigue contando durante las pausas y no detecta adelantos ni errores de Drive.
Al salir de la clase se cancela; al volver empieza de nuevo. Sin duración registrada se usa
el botón manual, que también sigue disponible en las demás clases. La interfaz nunca muestra la URL.
YouTube utiliza el reproductor oficial; no requiere API key. Usa videos no listados
con inserción habilitada. Sus enlaces pueden compartirse fuera de la app: el MVP
no ofrece protección anticopia ni revoca enlaces ya conocidos.

En YouTube se guarda la finalización de clases. La reanudación al segundo exacto
se conserva para archivos directos. Portadas e instructoras usan URLs de imágenes.
La foto de perfil subida desde el dispositivo sigue siendo local.

## Código

| Ruta | Responsabilidad |
|---|---|
| `lib/main.dart` | Inicializa Firebase y registra el backend |
| `lib/data/backend.dart` | Contrato usado por las pantallas |
| `lib/data/firebase_backend.dart` | Perfiles, roles, catálogo, solicitudes, inscripciones y progreso |
| `lib/data/firebase_auth_backend.dart` | Operaciones de Authentication reutilizadas |
| `lib/data/local_backend.dart` | Backend demo de los tests |
| `lib/widgets/admin_access_panel.dart` | Gestión manual de accesos |
| `lib/widgets/youtube_video_view.dart` | Reproductor embebido |
| `lib/utils/video_url.dart` | Validación de enlaces de video |
| `assets/data/catalog.json` | Ejemplos importables como borradores |
| `firestore.rules` | Permisos y validación de escrituras |
| `security_tests/` | Pruebas de permisos con el emulador real |

FirebaseBackend reutiliza el login y sustituye todas las operaciones locales de
catálogo y datos de alumnos. Los precios se expresan en céntimos de sol.

## Verificar

```bash
flutter analyze
flutter test
flutter build web
```

Las pruebas Dart usan dobles y no crean cuentas remotas.
Para verificar las reglas reales, con Node y Java disponibles:

```bash
cd security_tests
npm.cmd ci
npm.cmd test
```

El emulador usa `demo-movea`, nunca `movea-server`. El CLI de pruebas está fijado
a la rama 14 por compatibilidad con Java 17. El CLI de despliegue puede ser más reciente.

## Límites actuales

- El panel carga la lista completa de alumnos: pensado para un grupo inicial pequeño.
- No hay cobro real: el pago es simulado y habilita el acceso al instante (las reglas permiten que la alumna se inscriba sola en cursos publicados). Para cobrar de verdad habría que volver a restringir `enrollments` y `purchases` a un servidor. No hay facturación, reembolsos automáticos, notificaciones ni instructor editor.
- Los roles se asignan en la consola.
- Borrar cursos elimina contenido y referencias en paquetes; conserva datos históricos de acceso y progreso.
- Los borrados de más de 450 escrituras se rechazan antes de modificar datos.
- Revisa las muestras importadas antes de publicarlas.
- Compilar la aplicación no publica automáticamente las reglas de Firebase.
