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

  /// Datos de envío (solo si la compra incluye productos de la tienda).
  final ShippingInfo? shipping;

  const Purchase({
    required this.id,
    required this.totalCents,
    required this.status,
    required this.createdAt,
    this.items = const [],
    this.shipping,
  });
}

class PurchaseItem {
  final String itemType;
  final String? courseId;
  final String? packageId;
  final int priceCents; // total de la línea (precio × cantidad)

  // Solo productos de la tienda:
  final String? productId;
  final String? name; // nombre del producto al momento de comprar
  final String? variant; // talla
  final int quantity;

  const PurchaseItem({
    required this.itemType,
    this.courseId,
    this.packageId,
    this.priceCents = 0,
    this.productId,
    this.name,
    this.variant,
    this.quantity = 1,
  });

  factory PurchaseItem.fromJson(Map<String, dynamic> j) => PurchaseItem(
        itemType: (j['item_type'] ?? 'course') as String,
        courseId: _str(j['course_id']),
        packageId: _str(j['package_id']),
        priceCents: _int(j['price_cents']),
        productId: _str(j['product_id']),
        name: _str(j['name']),
        variant: _str(j['variant']),
        quantity: j['quantity'] == null ? 1 : _int(j['quantity']),
      );
}

/// 'course' | 'package' | 'product'
class CartItem {
  final String itemType;
  final String itemId;
  final String title;

  /// Precio unitario. El total de la línea es [priceCents] × [quantity].
  final int priceCents;
  final String? imageUrl;

  /// Talla (solo productos).
  final String? variant;
  final int quantity;

  const CartItem({
    required this.itemType,
    required this.itemId,
    required this.title,
    required this.priceCents,
    this.imageUrl,
    this.variant,
    this.quantity = 1,
  });

  int get lineCents => priceCents * quantity;
  bool get isProduct => itemType == 'product';

  bool isLine(String type, String id, [String? v]) => itemType == type && itemId == id && variant == v;

  CartItem withQuantity(int q) => CartItem(
        itemType: itemType,
        itemId: itemId,
        title: title,
        priceCents: priceCents,
        imageUrl: imageUrl,
        variant: variant,
        quantity: q,
      );

  Map<String, dynamic> toJson() => {
        'item_type': itemType,
        'item_id': itemId,
        'title': title,
        'price_cents': priceCents,
        'image_url': imageUrl,
        'variant': variant,
        'quantity': quantity,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        itemType: j['item_type'] as String,
        itemId: j['item_id'] as String,
        title: (j['title'] ?? '') as String,
        priceCents: _int(j['price_cents']),
        imageUrl: _str(j['image_url']),
        variant: _str(j['variant']),
        quantity: j['quantity'] == null ? 1 : _int(j['quantity']),
      );
}

/// Datos de envío de un pedido de la tienda.
class ShippingInfo {
  final String name;
  final String phone;
  final String address;
  final String city;
  final String notes;

  const ShippingInfo({required this.name, required this.phone, required this.address, required this.city, this.notes = ''});

  /// Mensaje para mostrar si falta algo, o null si está completo.
  String? validate() {
    if (name.trim().isEmpty) return 'Escribe el nombre de quien recibe.';
    if (phone.trim().length < 6) return 'Escribe un teléfono de contacto.';
    if (address.trim().isEmpty) return 'Escribe la dirección de entrega.';
    if (city.trim().isEmpty) return 'Escribe la ciudad.';
    if (name.length > 100 || phone.length > 30 || address.length > 200 || city.length > 80 || notes.length > 300) {
      return 'Algún dato de envío es demasiado largo.';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'notes': notes.trim(),
      };

  static ShippingInfo? fromJson(dynamic j) {
    if (j is! Map) return null;
    return ShippingInfo(
      name: _str(j['name']) ?? '',
      phone: _str(j['phone']) ?? '',
      address: _str(j['address']) ?? '',
      city: _str(j['city']) ?? '',
      notes: _str(j['notes']) ?? '',
    );
  }
}

/// Producto de la tienda (ropa o accesorios).
class Product {
  final String id;
  final String name;
  final String description;

  /// 'ropa' | 'accesorios'
  final String category;
  final int priceCents;

  /// Enlaces de las fotos; la primera es la portada.
  final List<String> images;

  /// Tallas, en orden. Vacío = sin tallas (talla única).
  final List<String> sizes;

  /// Unidades disponibles por talla (clave 'Única' si no hay tallas).
  final Map<String, int> stock;
  final bool isPublished;
  final int sortOrder;

  const Product({
    required this.id,
    required this.name,
    this.description = '',
    this.category = 'ropa',
    this.priceCents = 0,
    this.images = const [],
    this.sizes = const [],
    this.stock = const {},
    this.isPublished = true,
    this.sortOrder = 0,
  });

  static const categories = {'ropa': 'Ropa', 'accesorios': 'Accesorios'};
  static const singleSize = 'Única';

  /// Opciones que la compradora puede elegir.
  List<String> get variants => sizes.isEmpty ? const [singleSize] : sizes;
  int stockOf(String variant) => stock[variant] ?? 0;
  int get totalStock => variants.fold(0, (s, v) => s + stockOf(v));
  bool get soldOut => totalStock <= 0;
  String? get cover => images.isEmpty ? null : images.first;

  /// Datos del documento de producto (el stock va aparte, en su subcolección).
  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'category': category,
        'price_cents': priceCents,
        'images': images,
        'sizes': sizes,
        'is_published': isPublished,
        'sort_order': sortOrder,
      };

  factory Product.fromJson(Map<String, dynamic> j, {Map<String, int>? stock}) => Product(
        id: (j['id'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        category: Product.categories.containsKey(j['category']) ? j['category'] as String : 'ropa',
        priceCents: _int(j['price_cents']),
        images: [for (final i in (j['images'] as List? ?? const [])) i.toString()],
        sizes: [for (final i in (j['sizes'] as List? ?? const [])) i.toString()],
        stock: stock ?? {for (final e in ((j['stock'] as Map?) ?? const {}).entries) '${e.key}': _int(e.value)},
        isPublished: j['is_published'] != false,
        sortOrder: _int(j['sort_order']),
      );

  Product copyWith({String? id, List<String>? images, List<String>? sizes, Map<String, int>? stock, int? sortOrder}) =>
      Product(
        id: id ?? this.id,
        name: name,
        description: description,
        category: category,
        priceCents: priceCents,
        images: images ?? this.images,
        sizes: sizes ?? this.sizes,
        stock: stock ?? this.stock,
        isPublished: isPublished,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  /// Primer problema de validación, o null.
  String? validate() {
    if (name.trim().isEmpty || name.length > 120) return 'El nombre es obligatorio (máx. 120 caracteres).';
    if (description.length > 2000) return 'La descripción es muy larga (máx. 2000).';
    if (!categories.containsKey(category)) return 'Elige una categoría.';
    if (priceCents < 0 || priceCents > 10000000) return 'Precio no válido.';
    if (images.length > 8) return 'Máximo 8 fotos por producto.';
    if (sizes.length > 20) return 'Máximo 20 tallas.';
    if (sizes.toSet().length != sizes.length) return 'Hay tallas repetidas.';
    for (final s in sizes) {
      if (s.trim().isEmpty || s.length > 20 || s.contains('/')) return 'Talla no válida: "$s".';
    }
    for (final v in variants) {
      final q = stock[v] ?? 0;
      if (q < 0 || q > 100000) return 'Stock no válido en la talla "$v".';
    }
    return null;
  }
}

/// Resultado de un fetch: datos + error opcional (igual que `{ data, error }` en api.ts).
class ApiResult<T> {
  final T data;
  final String? error;
  const ApiResult(this.data, [this.error]);
  bool get hasError => error != null;
}
