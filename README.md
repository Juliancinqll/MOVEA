# Movea — Escuela online de danza

| Carpeta         | Qué es                                                         |
|-----------------|----------------------------------------------------------------|
| `flutter_app/`  | **Front en Flutter** (web, Android, iOS). Es la versión activa. |
| `src/`          | Versión original en React + Vite + Tailwind (referencia)       |
| `supabase/`     | Esquema SQL del backend anterior. Ya no lo usa el front Flutter |

📖 **Guía completa:** [flutter_app/README.md](flutter_app/README.md)

---

## Levantar el front

```bash
cd flutter_app
flutter pub get
flutter run -d chrome
```

El login usa Firebase Authentication del proyecto `movea-server`. Activa
**Authentication → Método de acceso → Correo electrónico/contraseña** en Firebase
y crea una cuenta desde la app. Las cuentas demo locales no sirven para este login.
El catálogo, los roles, las solicitudes, las inscripciones y el progreso usan Firestore.
Los videos pueden reproducirse desde YouTube. Los accesos se habilitan manualmente.
Sigue la [configuración paso a paso](flutter_app/FIREBASE_SETUP.md) antes de usar la app.

Si `flutter` no se reconoce, agrégalo al PATH (una vez) y abre una terminal nueva:

```powershell
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ';C:\Users\plorenzo\flutter\bin', 'User')
```

## Backend

`FirebaseBackend` usa Authentication y Firestore con reglas por rol. Administración
gestiona el catálogo y habilita cursos; los alumnos solicitan acceso y guardan su avance.
No se procesan pagos automáticos. Las fotos de perfil subidas siguen siendo locales.
