import 'dart:typed_data';

import '../data/backend.dart';
import '../models/models.dart';
import '../models/promotions.dart';

/// Punto de acceso único de las pantallas a los datos.
/// Delega en el [Backend] registrado en `main.dart` (hoy `LocalBackend`,
/// mañana `FirebaseBackend`). Las pantallas no cambian al cambiar de backend.
class Api {
  Api._();

  static late Backend backend;

  // Catálogo
  static Future<ApiResult<List<Course>>> fetchCourses() => backend.fetchCourses();
  static Future<ApiResult<List<Course>>> fetchFeaturedCourses() => backend.fetchFeaturedCourses();
  static Future<ApiResult<(Course?, List<CourseModule>)>> fetchCourseDetail(String id) =>
      backend.fetchCourseDetail(id);
  static Future<ApiResult<List<CoursePackage>>> fetchPackages() => backend.fetchPackages();
  static Future<ApiResult<List<Instructor>>> fetchInstructors() => backend.fetchInstructors();

  // Alumna
  static Future<ApiResult<List<String>>> fetchEnrolledCourseIds() => backend.fetchEnrolledCourseIds();
  static Future<ApiResult<Map<String, LessonProgress>>> fetchLessonProgress() => backend.fetchLessonProgress();
  static Future<String?> upsertProgress(String lessonId, bool completed, int positionSeconds) =>
      backend.upsertProgress(lessonId, completed, positionSeconds);
  static Future<ApiResult<CheckoutResult>> checkoutCart(List<CartItem> items, {ShippingInfo? shipping}) =>
      backend.checkout(items, shipping: shipping);
  static Future<ApiResult<List<Purchase>>> fetchPurchases() => backend.fetchPurchases();

  // Tienda
  static Future<ApiResult<List<Product>>> fetchProducts() => backend.fetchProducts();
  static Future<ApiResult<Product?>> fetchProduct(String id) => backend.fetchProduct(id);
  static Future<ApiResult<String>> saveProduct(Product p) => backend.saveProduct(p);
  static Future<String?> deleteProduct(String id) => backend.deleteProduct(id);

  // Promociones
  static Future<ApiResult<PromoSettings>> fetchPromoSettings() => backend.fetchPromoSettings();
  static Future<String?> savePromoSettings(PromoSettings s) => backend.savePromoSettings(s);
  static Future<ApiResult<bool>> isFirstPurchaseEligible() => backend.isFirstPurchaseEligible();
  static Future<ApiResult<Subscription?>> fetchSubscription() => backend.fetchSubscription();
  static Future<String?> subscribe({String plan = SubscriptionPlan.monthly}) => backend.subscribe(plan: plan);
  static Future<String?> cancelSubscription() => backend.cancelSubscription();

  // Pagos (admin)
  static Future<ApiResult<List<StudentPurchase>>> fetchAllPurchases() => backend.fetchAllPurchases();
  static Future<ApiResult<List<StudentSubscription>>> fetchAllSubscriptions() => backend.fetchAllSubscriptions();
  static Future<String?> setSubscriptionAccess(String uid, bool active) => backend.setSubscriptionAccess(uid, active);

  // Perfil
  static Future<String?> updateProfile({String? displayName, Uint8List? avatarBytes, bool removeAvatar = false}) =>
      backend.updateProfile(displayName: displayName, avatarBytes: avatarBytes, removeAvatar: removeAvatar);
  static Future<String?> changeEmail(String newEmail, String currentPassword) =>
      backend.changeEmail(newEmail, currentPassword);
  static Future<String?> changePassword(String currentPassword, String newPassword) =>
      backend.changePassword(currentPassword, newPassword);

  // Administración
  static Future<ApiResult<String>> saveInstructor(Instructor i) => backend.saveInstructor(i);
  static Future<String?> deleteInstructor(String id) => backend.deleteInstructor(id);
  static Future<ApiResult<String>> saveCourse(Course c) => backend.saveCourse(c);
  static Future<String?> deleteCourse(String id) => backend.deleteCourse(id);
  static Future<ApiResult<String>> saveModule(CourseModule m) => backend.saveModule(m);
  static Future<String?> deleteModule(String id) => backend.deleteModule(id);
  static Future<ApiResult<String>> saveLesson(Lesson l) => backend.saveLesson(l);
  static Future<String?> deleteLesson(String id) => backend.deleteLesson(id);
  static Future<ApiResult<String>> savePackage(CoursePackage p, List<String> courseIds) =>
      backend.savePackage(p, courseIds);
  static Future<String?> deletePackage(String id) => backend.deletePackage(id);
}
