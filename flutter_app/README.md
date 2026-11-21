# Móvea — App Flutter (front)

Plataforma de cursos de danza **Móvea** en Flutter (antes React + Vite + Tailwind). Mantiene el mismo diseño y funciona en **Web, Android e iOS** con el mismo código.

La aplicación permite explorar cursos de baile, consultar su detalle y ver una clase gratuita de muestra. La usuaria puede comprar cursos o paquetes con un pago simulado y acceder al contenido desde "Mis cursos". Cada curso tiene módulos y clases en video, con seguimiento de progreso. Incluye un panel de administración para gestionar el contenido y cuentas de prueba para alumna y administración.

> **Estado del backend:** la app **no depende de ningún servidor**. Por ahora usa un backend local (`LocalBackend`) que guarda todo en el dispositivo. El backend real será **Firebase** y se conectará más adelante sin tocar las pantallas (ver sección 4).

---

## 1. Puesta en marcha

Requisitos: Flutter 3.24 o superior (Dart 3.5+). Verificado con **Flutter 3.47.9**: `flutter analyze` sin avisos, 41 tests en verde y `flutter build web` correcto.

Flutter está instalado en `C:\Users\plorenzo\flutter`. Si `flutter` no se reconoce en la terminal, agrégalo al PATH una vez y abre una terminal nueva:

```powershell
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ';C:\Users\plorenzo\flutter\bin', 'User')
```

Levantar la app:

```bash
cd flutter_app
flutter pub get
flutter run -d chrome        # web
flutter run -d android       # Android (emulador o dispositivo)
```

No hace falta ninguna credencial ni archivo `.env`. Con la app corriendo, en la terminal: `r` recarga en caliente, `R` reinicia y `q` sale.

### Cuentas de prueba

La pantalla de login tiene botones que las rellenan solas:

| Rol    | Correo               | Contraseña  | Qué trae                                                      |
|--------|----------------------|-------------|---------------------------------------------------------------|
| Alumna | `alumno@movea.dance` | `alumno123` | *Ballet Inicial* comprado, 2 clases completadas y 1 a medias  |
| Admin  | `admin@movea.dance`  | `admin123`  | Acceso al panel de **Administración**                         |

También puedes registrarte con cualquier correo. Todo (cuentas, compras, progreso y cambios del admin) **se conserva entre sesiones**. Para empezar de cero en web, borra el `localStorage` del sitio o usa una ventana de incógnito.

### Build de producción

```bash
flutter build web
flutter build apk
flutter build ipa
```

---

## 2. Módulos de la primera versión

| Módulo | Qué incluye | Dónde |
|---|---|---|
| Inicio y catálogo | Cursos destacados; buscador y filtros por estilo, nivel, instructora y precio; pestaña de paquetes | `home_page.dart`, `catalog_page.dart` |
| Detalle del curso | Descripción, instructora, nivel, duración, temario, clase de muestra gratuita, precio y paquetes que lo incluyen | `course_detail_page.dart` |
| Registro e inicio de sesión | Crear cuenta, iniciar y cerrar sesión, recuperar contraseña (simulado) | `auth_page.dart` |
| Carrito y compra | Añadir y quitar cursos o paquetes, total y pago simulado. **Sin duplicados**: lo ya comprado aparece como "Comprado" o "Ya lo tienes" y no se puede volver a añadir; el pago además se salta lo que ya tienes | `cart_drawer.dart`, `LocalBackend.checkout` |
| Mis cursos | Cursos comprados con % de avance y clases pendientes, banner **"Continúa donde lo dejaste"** y botón "Continuar" por curso | `my_courses_page.dart` |
| Reproductor de clases | Video, módulos y lecciones, anterior y siguiente, **marcar como completada**; recuerda el segundo exacto donde te quedaste | `learn_page.dart` |
| Progreso | % por curso y clases pendientes, en Mis cursos y en el reproductor | `library_controller.dart` |
| Perfil | Foto (subida desde galería u ordenador), nombre, cambio de correo y de contraseña, historial de compras con detalle | `profile_page.dart` |
| Administración | Crear, editar y eliminar **cursos, módulos, clases, instructoras y paquetes**; borrado en cascada y confirmación antes de borrar | `admin_page.dart`, `admin_course_page.dart` |
| Datos de prueba | 6 cursos, 16 módulos, 35 clases, 4 instructoras, 2 paquetes, alumna y admin de prueba | `assets/data/catalog.json`, `LocalBackend` |

**Modelo de contenido:**

- Un **curso** contiene **módulos**, y cada módulo contiene **clases** en video.
- Un **paquete** reúne varios cursos; comprarlo desbloquea todos sus cursos.
- En esta versión **no se venden clases sueltas**: la compra desbloquea el curso completo.
- Las clases marcadas como *muestra gratuita* se pueden ver sin comprar.

En todas las pantallas hay estado de carga, mensaje de error con "Reintentar" y pantalla vacía. El diseño se adapta a móvil, tablet y escritorio.

### Tests

```bash
flutter test
```

- `test/format_test.dart`: formateo de precios y duraciones.
- `test/local_backend_test.dart`: catálogo, login, compra sin duplicados, progreso, datos demo, perfil (foto, correo y contraseña), permisos de admin, y CRUD con borrado en cascada y persistencia.
- `test/app_smoke_test.dart`: renderiza las 10 pantallas, incluidas las de admin, a tamaño escritorio, tablet y móvil, y falla si hay desbordes o errores de layout.

---

## 3. Estructura

```
flutter_app/
├── assets/
│   ├── images/logo.png             ← logo
│   └── data/catalog.json           ← catálogo inicial: instructoras, cursos, módulos, clases, paquetes
├── lib/
│   ├── main.dart                   ← elige el backend, providers y router
│   ├── router.dart                 ← rutas (go_router) + protección de rutas
│   ├── data/
│   │   ├── backend.dart            ← INTERFAZ del backend (contrato UI ↔ datos)
│   │   └── local_backend.dart      ← implementación local actual
│   ├── services/api.dart           ← fachada que usan las pantallas (delega en el backend)
│   ├── theme/app_theme.dart        ← colores, tipografías y breakpoints
│   ├── models/models.dart          ← Course, CourseModule, Lesson, CoursePackage, Instructor...
│   ├── state/
│   │   ├── auth_controller.dart    ← sesión y perfil
│   │   ├── library_controller.dart ← cursos comprados y progreso (global)
│   │   ├── cart_controller.dart    ← carrito persistente
│   │   └── ui_controller.dart      ← toast y apertura del carrito
│   ├── utils/format.dart           ← formatPrice / formatDuration
│   ├── widgets/
│   │   ├── site_shell.dart         ← topline, navbar, búsqueda, menús, footer, toast
│   │   ├── cart_drawer.dart        ← drawer del carrito
│   │   ├── course_card.dart        ← tarjeta (con progreso) y grid de cursos
│   │   ├── states.dart             ← Spinner / ErrorState / EmptyState
│   │   ├── video_view.dart         ← reproductor de video con controles
│   │   ├── admin_forms.dart        ← diálogos, campos y confirmaciones del admin
│   │   └── common.dart             ← botones, títulos, grid, imágenes, avatar, barra de progreso
│   └── pages/
│       ├── home_page.dart          ← Inicio
│       ├── catalog_page.dart       ← Catálogo (búsqueda, filtros, paquetes)
│       ├── course_detail_page.dart ← Detalle de curso
│       ├── auth_page.dart          ← Login / registro / recuperar contraseña
│       ├── my_courses_page.dart    ← Mis cursos + continuar
│       ├── learn_page.dart         ← Reproductor de clases + progreso
│       ├── profile_page.dart       ← Perfil + historial de compras
│       ├── admin_page.dart         ← Admin: cursos, instructoras, paquetes
│       └── admin_course_page.dart  ← Admin: editar curso, módulos y clases
└── test/
```

### Rutas

| Ruta                          | Página                        | Requiere sesión |
|-------------------------------|-------------------------------|-----------------|
| `/`                           | Inicio                        | No              |
| `/catalog?q=texto`            | Catálogo                      | No              |
| `/course/:id`                 | Detalle de curso              | No              |
| `/auth`                       | Login / registro              | No              |
| `/my-courses`                 | Mis cursos                    | Sí              |
| `/learn/:courseId/:lessonId?` | Reproductor de clases         | Sí              |
| `/profile`                    | Perfil                        | Sí              |
| `/admin`                      | Administración                | Sí (admin)      |
| `/admin/course/:id`           | Editar curso (`new` = crear)  | Sí (admin)      |

En web las URLs usan hash (`/#/catalog`).

---

## 4. Backend: hoy local, mañana Firebase

Las pantallas **nunca** hablan con el backend directamente. Solo usan `Api` (datos) y `AuthController` (sesión), y ambos delegan en la interfaz `Backend` de `lib/data/backend.dart`:

```
Pantallas ──► Api / AuthController / LibraryController ──► Backend (interfaz)
                                                              ├── LocalBackend     ← ahora
                                                              └── FirebaseBackend  ← por hacer
```

### Qué hace `LocalBackend`

- **Catálogo:** la primera vez lo copia de `assets/data/catalog.json`. Desde ahí vive en `shared_preferences`, así que los cambios del panel de admin persisten.
- **Usuarios, sesión, compras, inscripciones y progreso:** los guarda en `shared_preferences` (en web, `localStorage`). La foto de perfil se guarda como imagen base64.
- **Permisos:** las operaciones de administración devuelven "No autorizado" si la sesión no es de admin.
- ⚠️ Guarda las contraseñas en texto plano. **Es solo para desarrollo y demo**, no para producción.

### Pasos para conectar Firebase

1. `flutter pub add firebase_core firebase_auth cloud_firestore firebase_storage`, y luego `flutterfire configure`.
2. Crea `lib/data/firebase_backend.dart` con `class FirebaseBackend implements Backend` e implementa cada método de la interfaz:
   - **Auth / perfil:** Firebase Auth. Para la foto, sube `avatarBytes` a Storage y guarda la URL. Para cambiar el correo o la contraseña, reautentica con la contraseña actual.
   - **Catálogo y admin:** Firestore.
   - **Compra:** Cloud Function.
3. En `lib/main.dart` cambia **una línea**:
   ```dart
   final Backend backend = FirebaseBackend();   // antes: LocalBackend()
   ```
4. Carga el catálogo inicial en Firestore a partir de `assets/data/catalog.json`.

Estructura de Firestore sugerida (refleja el modelo actual):

| Colección / documento                    | Contenido                                             |
|------------------------------------------|-------------------------------------------------------|
| `instructors/{id}`                       | name, bio, avatar_url                                 |
| `courses/{id}`                           | title, description, style, level, price_cents, image_url, sample_video_url, instructor_id, duration_text, is_featured, sort_order |
| `courses/{id}/modules/{id}`              | title, sort_order                                     |
| `courses/{id}/modules/{id}/lessons/{id}` | title, duration_seconds, video_url, is_free_sample, sort_order |
| `packages/{id}`                          | title, description, price_cents, image_url, course_ids[] |
| `users/{uid}`                            | email, display_name, avatar_url, role (`student` / `admin`) |
| `users/{uid}/enrollments/{courseId}`     | purchase_id, created_at                               |
| `users/{uid}/purchases/{id}`             | total_cents, status, created_at, items[]              |
| `users/{uid}/progress/{lessonId}`        | completed, position_seconds, updated_at (`updated_at` alimenta "Continuar") |

Recomendaciones:

- **Checkout:** hazlo en una **Cloud Function**, no en el cliente. Así el precio y las inscripciones no se pueden manipular. La lógica a replicar está en `LocalBackend.checkout()`: se salta los cursos ya comprados y los paquetes cuyos cursos ya se tienen todos.
- **Rol admin:** guárdalo en un custom claim o en `users/{uid}.role`. Las escrituras en el catálogo deben estar permitidas solo para admin en las **Firestore Rules**, no solo en la UI.
- **Borrados en cascada:** al borrar un curso hay que borrar también sus módulos y clases y quitarlo de `packages.course_ids`. Hazlo en una Cloud Function o en un batch, igual que hace `LocalBackend.deleteCourse()`.
- **Mensajes de error:** `signIn` y `signUp` devuelven textos que la UI traduce (`Invalid login credentials`, `User already registered`, `Password should be…`). Mapea los códigos de Firebase Auth (`invalid-credential`, `email-already-in-use`, `weak-password`) a esos textos, o actualiza `_translateError` en `auth_page.dart`.

---

## 5. Notas

- **Moneda:** precios en soles peruanos (`S/ 19.00`). El símbolo está en una sola constante, `currencySymbol` en `lib/utils/format.dart`. Internamente los precios se guardan en céntimos (`price_cents`).
- **Iconos:** se usa `lucide_icons_flutter`. El paquete `lucide_icons` no compila con Flutter 3.47. Lucide ya no incluye logos de marcas, así que en el footer Instagram/YouTube se muestran con `camera` y `squarePlay`.
- **Fuentes:** `google_fonts` descarga DM Sans y Playfair Display en tiempo de ejecución. Para que la app funcione offline, guarda los `.ttf` en `assets/google_fonts/` y decláralos en `pubspec.yaml`. En los tests se desactiva con `AppText.useGoogleFonts = false`.
- **Foto de perfil:** usa `image_picker` (galería en móvil, selector de archivos en web). En iOS hay que añadir `NSPhotoLibraryUsageDescription` en `ios/Runner/Info.plist` antes de publicar.
- **Imágenes y videos:** vienen de Pexels y de un bucket público de Google. Cuando exista Firebase, conviene moverlos a Firebase Storage.
- **Android release:** agrega `<uses-permission android:name="android.permission.INTERNET"/>` en `android/app/src/main/AndroidManifest.xml`.
- **Proyecto web:** `src/`, `package.json` y `supabase/` son la versión React anterior. El front Flutter no los usa.
