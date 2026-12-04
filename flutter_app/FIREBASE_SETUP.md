# Puesta en marcha de Movea

Proyecto Firebase: `movea-server`. La aplicación activa está en `flutter_app/`.
Este MVP usa Authentication, Firestore, enlaces de imágenes y videos embebidos de YouTube.
No necesita Cloud Functions, Firebase Storage ni una pasarela de pago para este flujo.
El uso de Firebase queda sujeto a las cuotas de tu plan.

## 1. Activar el acceso

En Firebase → **Authentication → Método de acceso**, habilita **Correo electrónico/contraseña**
y **Google** (ver el apartado «Acceso con Google» más abajo). No hace falta habilitar acceso anónimo.

## 2. Crear Firestore

En **Firestore Database → Crear base de datos**:

- Edición Standard.
- Identificador `(default)`.
- Selecciona la ubicación de tus datos antes de confirmar: no se cambia después para esa base.
- Modo de producción.

No uses reglas de acceso abierto. Las reglas iniciales de producción bloquean todo hasta el siguiente paso.

## 3. Publicar las reglas del proyecto

En Git Bash, desde `flutter_app/`:

```bash
firebase.cmd login
firebase.cmd deploy --only "firestore:rules,firestore:indexes" --project movea-server
```

Esto publica `firestore.rules` y la configuración de índices de `firebase.json`.
No publica la página ni carga cursos. Las reglas se prueban por separado con un emulador.
Si prefieres la consola, copia TODO `firestore.rules` en **Firestore → Reglas** y pulsa **Publicar**.

## 4. Crear tu cuenta y asignar el primer administrador

Arranca la aplicación desde Git Bash:

```bash
/c/Users/plorenzo/flutter/bin/flutter.bat run -d chrome --web-port=5000
```

1. Regístrate con tu correo real en la app.
2. En **Authentication → Usuarios**, copia el UID de esa cuenta.
3. En **Firestore → Datos → users**, abre el documento cuyo ID sea ese UID.
4. Cambia únicamente `role` de `student` a `admin` (tipo string).
5. La aplicación escucha el cambio. Si no aparece **Administración**, recarga la página.

Si no existe el documento `users/{uid}`, comprueba las reglas publicadas y vuelve a iniciar sesión en la app.
Crear una cuenta desde la consola de Authentication no crea su perfil hasta que entra en Movea.
Ningún cliente, ni siquiera uno con rol admin, puede cambiar roles: se asignan en la consola.

## 5. Crear o cargar contenido

En **Administración → Cursos** puedes:

- Crear un curso, añadir sus módulos y clases, y activar **Publicado** cuando esté listo.
- Usar **Cargar catálogo de ejemplo**. Crea los ejemplos como borradores y conserva los registros existentes.
- Editar instructoras y paquetes desde sus pestañas.

Los ejemplos incluyen imágenes y videos de muestra: revisa o reemplaza esos enlaces antes de publicar.
El campo **Video de presentación** y las clases marcadas **Muestra gratuita** son públicos.
Los demás enlaces de video se guardan en `lesson_videos`, separados del temario público.

## 6. Agregar videos de YouTube

1. Sube tu video a YouTube.
2. Elige visibilidad **No listado** y permite la inserción del video.
3. Copia un enlace `https://www.youtube.com/watch?v=...` o `https://youtu.be/...`.
4. Pégalo en **Editar clase → Enlace de YouTube o video** y guarda.
5. Abre la clase desde la app y pulsa reproducir. También se admiten enlaces HTTPS directos a `.mp4`, `.webm` o `.m3u8` compatibles con el navegador.

No se necesita una API key de YouTube. Se conservan sus controles y el botón de pantalla completa.
En YouTube el avance mínimo es **Marcar como completada** (también se marca al finalizar).
La reanudación al segundo exacto solo se conserva para archivos directos en esta versión.

**Un video no listado no es privado:** quien obtenga su enlace puede compartirlo y verlo fuera de Movea.
Retirar una inscripción impide nuevas lecturas del enlace desde la app; no invalida un enlace ya compartido ni una reproducción ya iniciada.
Videos privados, con restricciones o con inserción desactivada pueden no reproducirse en la app.

## 7. Inscripciones manuales

1. El alumno se registra y selecciona cursos (o un paquete).
2. En su selección pulsa **Solicitar acceso**. No se procesa un pago ni se desbloquean cursos.
3. En **Administración → Alumnos y accesos**, busca su correo y selecciónalo.
4. Revisa las solicitudes, coordina el pago por tu canal habitual y activa el curso correspondiente.
5. El alumno entra en **Mis cursos → Actualizar accesos**.
6. Para retirar el acceso, desactiva el curso en el mismo panel y confirma.

Las solicitudes de paquetes se desglosan en sus cursos. Puedes habilitar cada curso individualmente.
Los precios mostrados son informativos: no hay cobros, comprobantes ni conciliación automática.
Si eliminas o despublicas un curso, deja de aparecer en el catálogo y la biblioteca del alumno.
Eliminar un curso borra su contenido; conserva las referencias históricas de solicitudes, accesos y progreso.

## 8. Verificar antes de compartir la app

- Registra otra cuenta de alumno en una ventana de incógnito.
- Comprueba que no aparece Administración ni puede entrar a `/#/admin`.
- Confirma que ve el catálogo y las muestras, pero no clases de pago sin inscripción.
- Envía una solicitud: el acceso debe seguir bloqueado hasta que el admin lo habilite.
- Habilita el curso, actualiza accesos y marca una clase como completada.
- Recarga o entra desde otro navegador con la misma cuenta: el avance debe mantenerse.
- Retira el acceso, recarga la clase y confirma que vuelve a estar bloqueada.

## Desarrollo y pruebas

```bash
flutter analyze
flutter test
flutter build web
```

Pruebas de reglas reales con Node y Java 21 recomendado (CLI 14 fijado para compatibilidad con Java 17):

```bash
cd security_tests
npm.cmd ci
npm.cmd test
```

Estas pruebas usan el proyecto ficticio `demo-movea` y un emulador local, nunca la base real.
Las pruebas Dart usan dobles de Authentication y Firestore; no envían correos ni crean cuentas reales.

## Datos y límites actuales

- `users`: perfil y rol; el correo y nombre se sincronizan desde Authentication al entrar.
- `courses`, `modules`, `lessons`, `instructors`, `packages`: contenido del catálogo.
- `lesson_videos`: enlaces separados, accesibles con inscripción o como muestra.
- `users/{uid}/enrollments`: accesos escritos solo por administración.
- `users/{uid}/requests`: solicitudes de acceso; no equivalen a una compra.
- `users/{uid}/progress`: avance propio, validado por reglas.
- La foto de perfil subida sigue siendo local; portadas e imágenes de instructoras usan URLs.
- No hay búsqueda paginada de alumnos todavía; el panel está pensado para un catálogo y grupo inicial pequeños.
- Las operaciones de borrado grandes (más de 450 escrituras) se detienen antes de modificar datos.
- No se importan usuarios, contraseñas ni compras simuladas del backend local.
- Los archivos de reglas y configuración pueden versionarse; nunca agregues claves privadas de servicio.

## Acceso con Google

Registro e inicio de sesión son el mismo botón: si el correo de Google no tiene cuenta, Firebase la crea
y Movea genera su perfil (`users/{uid}`) con el rol `student`. No hacen falta claves ni paquetes extra.

1. **Authentication → Método de acceso → Agregar proveedor → Google → Habilitar.**
2. Elige el **nombre público del proyecto** y el **correo de asistencia** (aparecen en la ventana de Google). Guarda.
3. **Authentication → Configuración → Dominios autorizados:** `localhost` ya viene incluido (sirve para
   `flutter run -d chrome`). Agrega el dominio donde publiques la app (por ejemplo `movea-server.web.app` o
   tu dominio propio).
4. Pantalla de consentimiento (Google Cloud → APIs y servicios → Pantalla de consentimiento de OAuth): Firebase
   la configura al habilitar Google. Mientras esté en modo «Prueba» solo entran las cuentas añadidas como
   usuarios de prueba; para que entre cualquiera, pásala a **Producción**. Con los datos básicos (correo,
   nombre y foto) no requiere verificación de Google.
5. Si ya existía una cuenta con correo y contraseña con ese mismo correo, Firebase la reutiliza al entrar con
   Google (comportamiento por defecto «un correo, una cuenta»).

Las cuentas que solo entran con Google no tienen contraseña: en **Perfil** se oculta *Cambiar contraseña* y
*Cambiar correo*, que gestiona Google.

**Android** (no verificado en dispositivo): en **Configuración del proyecto → tus apps → Android**, agrega las
huellas **SHA-1 y SHA-256** de tu clave de firma (`cd android && ./gradlew signingReport`) y vuelve a descargar
`google-services.json`. **iOS**: agrega a `Info.plist` el esquema URL con el `REVERSED_CLIENT_ID` de
`GoogleService-Info.plist`.

## Si algo falla

- **Acceso por correo no habilitado:** revisa Authentication → Método de acceso.
- **Permiso denegado:** comprueba las reglas desplegadas, el UID y el rol; no abras el acceso a toda la base.
- **No aparece Administración:** revisa `users/{tu UID}.role`, que debe ser exactamente `admin`.
- **Catálogo vacío:** crea cursos o carga ejemplos y activa **Publicado**.
- **No aparece el curso del alumno:** confirma su inscripción activa y pulsa **Actualizar accesos**.
- **Video no disponible:** verifica enlace, visibilidad, restricciones e inserción en YouTube.
- **Dominio no autorizado:** agrega el dominio correspondiente en Authentication → Configuración → Dominios autorizados.
- **Google: «método de acceso no habilitado»:** habilita Google en Authentication → Método de acceso.
- **Google: la ventana se bloquea o se cierra sola:** permite las ventanas emergentes del sitio; si ocurre solo en un dominio nuevo, revisa los dominios autorizados.

Referencias: [Reglas por roles](https://firebase.google.com/docs/firestore/solutions/role-based-access),
[Reproductor YouTube](https://developers.google.com/youtube/iframe_api_reference),
[Visibilidad de videos](https://support.google.com/youtube/answer/157177).
