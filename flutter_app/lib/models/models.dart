// Modelos equivalentes a src/lib/types.ts

int _int(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
String? _str(dynamic v) => v?.toString();

class Profile {
  final String id;
  final String email;
  final String? displayName;
  final String? avatarUrl;
  final String role;

  const Profile({
    required this.id,
    required this.email,
    this.displayName,
    this.avatarUrl,
    this.role = 'student',
  });

  bool get isAdmin => role == 'admin';

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        email: (j['email'] ?? '') as String,
        displayName: _str(j['display_name']),
        avatarUrl: _str(j['avatar_url']),
        role: (j['role'] ?? 'student') as String,
      );
}

class Instructor {
  final String id;
  final String name;
  final String? bio;
  final String? avatarUrl;

  const Instructor({required this.id, required this.name, this.bio, this.avatarUrl});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'bio': bio, 'avatar_url': avatarUrl};

  factory Instructor.fromJson(Map<String, dynamic> j) => Instructor(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        bio: _str(j['bio']),
        avatarUrl: _str(j['avatar_url']),
      );
}

class Course {
  final String id;
  final String title;
  final String? description;
  final String style;
  final String level;
  final int priceCents;
  final String? imageUrl;
  final String? sampleVideoUrl;
  final String? instructorId;
  final String? durationText;
  final bool isFeatured;
  final bool isPublished;
  final int sortOrder;
  final Instructor? instructor;

  const Course({
    required this.id,
    required this.title,
    this.description,
    this.style = 'General',
    this.level = 'Todos los niveles',
    this.priceCents = 0,
    this.imageUrl,
    this.sampleVideoUrl,
    this.instructorId,
    this.durationText,
    this.isFeatured = false,
    this.isPublished = true,
    this.sortOrder = 0,
    this.instructor,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'style': style,
        'level': level,
        'price_cents': priceCents,
        'image_url': imageUrl,
        'sample_video_url': sampleVideoUrl,
        'instructor_id': instructorId,
        'duration_text': durationText,
        'is_featured': isFeatured,
        'is_published': isPublished,
        'sort_order': sortOrder,
      };

  factory Course.fromJson(Map<String, dynamic> j) {
    final ins = j['instructors'];
    return Course(
      id: j['id'] as String,
      title: (j['title'] ?? '') as String,
      description: _str(j['description']),
      style: (j['style'] ?? 'General') as String,
      level: (j['level'] ?? 'Todos los niveles') as String,
      priceCents: _int(j['price_cents']),
      imageUrl: _str(j['image_url']),
      sampleVideoUrl: _str(j['sample_video_url']),
      instructorId: _str(j['instructor_id']),
      durationText: _str(j['duration_text']),
      isFeatured: j['is_featured'] == true,
      isPublished: j['is_published'] != false,
      sortOrder: _int(j['sort_order']),
      instructor: ins is Map<String, dynamic> ? Instructor.fromJson(ins) : null,
    );
  }
}

class Lesson {
  final String id;
  final String moduleId;
  final String title;
  final int durationSeconds;
  final String? videoUrl;
  final bool isFreeSample;
  final int sortOrder;

  const Lesson({
    required this.id,
    required this.moduleId,
    required this.title,
    this.durationSeconds = 0,
    this.videoUrl,
    this.isFreeSample = false,
    this.sortOrder = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'module_id': moduleId,
        'title': title,
        'duration_seconds': durationSeconds,
        'video_url': videoUrl,
        'is_free_sample': isFreeSample,
        'sort_order': sortOrder,
      };

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        id: j['id'] as String,
        moduleId: j['module_id'] as String,
        title: (j['title'] ?? '') as String,
        durationSeconds: _int(j['duration_seconds']),
        videoUrl: _str(j['video_url']),
        isFreeSample: j['is_free_sample'] == true,
        sortOrder: _int(j['sort_order']),
      );
}

class CourseModule {
  final String id;
  final String courseId;
  final String title;
  final int sortOrder;
  final List<Lesson> lessons;

  const CourseModule({
    required this.id,
    required this.courseId,
    required this.title,
    this.sortOrder = 0,
    this.lessons = const [],
  });

  int get totalSeconds => lessons.fold(0, (s, l) => s + l.durationSeconds);

  Map<String, dynamic> toJson() => {'id': id, 'course_id': courseId, 'title': title, 'sort_order': sortOrder};

  factory CourseModule.fromJson(Map<String, dynamic> j, List<Lesson> lessons) => CourseModule(
        id: j['id'] as String,
        courseId: j['course_id'] as String,
        title: (j['title'] ?? '') as String,
        sortOrder: _int(j['sort_order']),
        lessons: lessons,
      );
}

class CoursePackage {
  final String id;
  final String title;
  final String? description;
  final int priceCents;
  final String? imageUrl;
  final List<Course> courses;

  const CoursePackage({
    required this.id,
    required this.title,
    this.description,
    this.priceCents = 0,
    this.imageUrl,
    this.courses = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price_cents': priceCents,
        'image_url': imageUrl,
      };

  factory CoursePackage.fromJson(Map<String, dynamic> j, List<Course> courses) => CoursePackage(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        description: _str(j['description']),
        priceCents: _int(j['price_cents']),
        imageUrl: _str(j['image_url']),
        courses: courses,
      );
}

class LessonProgress {
  final bool completed;
  final int positionSeconds;

  /// Última vez que se abrió/vio la clase (para "continuar donde lo dejaste").
  final DateTime? updatedAt;

  const LessonProgress({this.completed = false, this.positionSeconds = 0, this.updatedAt});
}

class Purchase {
  final String id;
  final int totalCents;
  final String status;
  final DateTime createdAt;
  final List<PurchaseItem> items;

  const Purchase({
    required this.id,
    required this.totalCents,
    required this.status,
    required this.createdAt,
    this.items = const [],
  });
}

class PurchaseItem {
  final String itemType;
  final String? courseId;
  final String? packageId;
  final int priceCents;

  const PurchaseItem({required this.itemType, this.courseId, this.packageId, this.priceCents = 0});

  factory PurchaseItem.fromJson(Map<String, dynamic> j) => PurchaseItem(
        itemType: (j['item_type'] ?? 'course') as String,
        courseId: _str(j['course_id']),
        packageId: _str(j['package_id']),
        priceCents: _int(j['price_cents']),
      );
}

/// 'course' | 'package'
class CartItem {
  final String itemType;
  final String itemId;
  final String title;
  final int priceCents;
  final String? imageUrl;

  const CartItem({
    required this.itemType,
    required this.itemId,
    required this.title,
    required this.priceCents,
    this.imageUrl,
  });

  Map<String, dynamic> toJson() => {
        'item_type': itemType,
        'item_id': itemId,
        'title': title,
        'price_cents': priceCents,
        'image_url': imageUrl,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        itemType: j['item_type'] as String,
        itemId: j['item_id'] as String,
        title: (j['title'] ?? '') as String,
        priceCents: _int(j['price_cents']),
        imageUrl: _str(j['image_url']),
      );
}

/// Resultado de un fetch: datos + error opcional (igual que `{ data, error }` en api.ts).
class ApiResult<T> {
  final T data;
  final String? error;
  const ApiResult(this.data, [this.error]);
  bool get hasError => error != null;
}
