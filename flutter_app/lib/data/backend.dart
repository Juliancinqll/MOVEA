import 'dart:typed_data';

import '../models/models.dart';
import '../models/promotions.dart';

/// Contrato entre la UI y el backend.
///
/// Las pantallas solo hablan con esta interfaz (a través de `Api` y
/// `AuthController`). FirebaseAuthBackend combina autenticación Firebase y
/// datos locales. LocalBackend se conserva para las pruebas sin servidor.
///
/// Convención: los métodos que devuelven `String?` devuelven `null` si todo
/// fue bien, o un mensaje de error para mostrar.
abstract class Backend {
  bool get supportsDemoAccounts;
  bool get supportsGoogleSignIn;

  /// false si la cuenta actual solo entra con Google (no tiene contraseña propia).
  bool get usesPasswordSignIn;
  bool get emailChangeRequiresVerification;
  bool get manualEnrollment;

  /// true si "Pagar" completa la compra al instante (pago simulado, sin cobro real).
  bool get instantCheckout;
  Future<ApiResult<List<Profile>>> fetchStudents();
  Future<ApiResult<List<String>>> fetchStudentEnrollments(String uid);
  Future<ApiResult<List<String>>> fetchAccessRequests(String uid);

  /// Plan de un alumno (solo administración). null = nunca se suscribió.
  Future<ApiResult<Subscription?>> fetchStudentSubscription(String uid);
  Future<String?> setCourseAccess(String uid, String courseId, bool active);
  Future<String?> importDemoCatalog();

  // ---------------------------------------------------------------- Auth

  /// Perfil de la sesión actual (o null si no hay sesión).
  Profile? get currentUser;

  /// Notifica cada cambio de sesión (login, logout, perfil actualizado).
  Stream<Profile?> get authChanges;

  /// Restaura la sesión guardada al arrancar la app.
  Future<void> init();

  Future<String?> signIn(String email, String password);
  Future<String?> signUp(String email, String password, String displayName);

  /// Entra (o crea la cuenta) con Google. Devuelve null si salió bien o si la
  /// persona cerró la ventana: en ese caso [currentUser] sigue siendo null.
  Future<String?> signInWithGoogle();
  Future<void> signOut();
  Future<String?> resetPassword(String email);

  // -------------------------------------------------------------- Perfil

  /// Actualiza nombre y/o foto. [avatarBytes] es la imagen elegida
  /// (en Firebase se subiría a Storage); [removeAvatar] quita la foto.
  Future<String?> updateProfile({String? displayName, Uint8List? avatarBytes, bool removeAvatar = false});
  Future<String?> changeEmail(String newEmail, String currentPassword);
  Future<String?> changePassword(String currentPassword, String newPassword);

  // ------------------------------------------------------------ Catálogo

  Future<ApiResult<List<Course>>> fetchCourses();
  Future<ApiResult<List<Course>>> fetchFeaturedCourses();
  Future<ApiResult<(Course?, List<CourseModule>)>> fetchCourseDetail(String id);
  Future<ApiResult<List<CoursePackage>>> fetchPackages();
  Future<ApiResult<List<Instructor>>> fetchInstructors();

  // ------------------------------------------------- Datos de la alumna

  Future<ApiResult<List<String>>> fetchEnrolledCourseIds();
  Future<ApiResult<Map<String, LessonProgress>>> fetchLessonProgress();
  Future<String?> upsertProgress(String lessonId, bool completed, int positionSeconds);
  Future<ApiResult<CheckoutResult>> checkout(List<CartItem> items, {ShippingInfo? shipping});
  Future<ApiResult<List<Purchase>>> fetchPurchases();

  // ----------------------------------------------------------- Tienda

  /// Productos publicados (administración ve también los borradores), con su stock.
  Future<ApiResult<List<Product>>> fetchProducts();
  Future<ApiResult<Product?>> fetchProduct(String id);

  /// Crea (id vacío) o actualiza un producto y su stock. Solo administración.
  Future<ApiResult<String>> saveProduct(Product product);
  Future<String?> deleteProduct(String id);

  // ------------------------------------------------------ Promociones

  /// Precios, descuentos y aspecto de las promociones (públicos: los ve cualquier visitante).
  Future<ApiResult<PromoSettings>> fetchPromoSettings();

  /// Guarda la configuración de promociones (solo administración).
  Future<String?> savePromoSettings(PromoSettings settings);

  /// true si es la primera compra de la alumna: el primer curso sale gratis.
  Future<ApiResult<bool>> isFirstPurchaseEligible();

  /// Suscripción mensual de la alumna (null si nunca se suscribió).
  Future<ApiResult<Subscription?>> fetchSubscription();

  /// Suscribe o renueva (pago simulado). El primer mes lleva descuento.
  /// Activa un plan ([SubscriptionPlan.monthly] o [SubscriptionPlan.plus]). El descuento del
  /// primer mes es solo del plan mensual y solo la primera vez.
  Future<String?> subscribe({String plan = SubscriptionPlan.monthly});

  /// Cancela la renovación; el acceso sigue hasta que termine el periodo pagado.
  Future<String?> cancelSubscription();

  // ------------------------------------------- Pagos (solo admin)

  /// Todas las compras de todos los alumnos, de la más reciente a la más antigua.
  Future<ApiResult<List<StudentPurchase>>> fetchAllPurchases();

  /// Cada alumno con su suscripción (o null si no tiene).
  Future<ApiResult<List<StudentSubscription>>> fetchAllSubscriptions();

  /// Activa (30 días, sin cobro) o cancela al instante la suscripción de un alumno.
  Future<String?> setSubscriptionAccess(String uid, bool active);

  // ------------------------------------------- Administración (solo admin)
  // Un id vacío ('') en save* significa "crear nuevo". Devuelven el id guardado.

  Future<ApiResult<String>> saveInstructor(Instructor instructor);
  Future<String?> deleteInstructor(String id);

  Future<ApiResult<String>> saveCourse(Course course);

  /// Borra el curso con sus módulos y clases, y lo quita de los paquetes.
  Future<String?> deleteCourse(String id);

  Future<ApiResult<String>> saveModule(CourseModule module);

  /// Borra el módulo con sus clases.
  Future<String?> deleteModule(String id);

  Future<ApiResult<String>> saveLesson(Lesson lesson);
  Future<String?> deleteLesson(String id);

  Future<ApiResult<String>> savePackage(CoursePackage package, List<String> courseIds);
  Future<String?> deletePackage(String id);
}

/// Resultado de una compra.
/// Si [message] no es null, no se compró nada (por ejemplo, ya tenía todo).
class CheckoutResult {
  final String? purchaseId;
  final int totalCents;
  final List<String> enrolledCourseIds;
  final String? message;

  const CheckoutResult({this.purchaseId, this.totalCents = 0, this.enrolledCourseIds = const [], this.message});
}
