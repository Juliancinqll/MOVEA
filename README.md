# Móvea — Escuela online de danza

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

No necesita backend ni credenciales. Usa un backend local con datos de ejemplo.
Cuentas de prueba: `alumno@movea.dance` / `alumno123` y `admin@movea.dance` / `admin123`. La pantalla de login las rellena con un botón.

Si `flutter` no se reconoce, agrégalo al PATH (una vez) y abre una terminal nueva:

```powershell
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ';C:\Users\plorenzo\flutter\bin', 'User')
```

## Backend

El backend será **Firebase** (pendiente). La app ya tiene la interfaz `Backend` (`flutter_app/lib/data/backend.dart`). Para conectarlo basta con crear `FirebaseBackend` y cambiar una línea en `main.dart`. Los pasos y el modelo de Firestore sugerido están en la [guía](flutter_app/README.md#3-backend-hoy-local-mañana-firebase).
