import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/library_controller.dart';
import '../state/promo_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/course_card.dart';
import '../widgets/product_card.dart';
import '../widgets/promo_card.dart';
import '../widgets/site_shell.dart';
import '../widgets/states.dart';

const _imgHero = 'https://images.pexels.com/photos/8463037/pexels-photo-8463037.jpeg?auto=compress&cs=tinysrgb&h=650&w=940';
const _imgFeet = 'https://images.pexels.com/photos/8281148/pexels-photo-8281148.jpeg?auto=compress&cs=tinysrgb&h=650&w=940';
const _imgClass = 'https://images.pexels.com/photos/6926734/pexels-photo-6926734.jpeg?auto=compress&cs=tinysrgb&h=650&w=940';

const _benefits = [
  'Clases grabadas para practicar a tu ritmo',
  'Nuevas coreografías cada mes',
  'Comunidad privada de bailarines',
  'Correcciones y acompañamiento cercano',
];

/// Equivalente a src/pages/HomePage.tsx
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _metodoKey = GlobalKey();
  List<Course> _featured = [];
  List<Course> _all = [];
  List<Product> _products = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([Api.fetchFeaturedCourses(), Api.fetchCourses(), Api.fetchProducts()]);
    if (!mounted) return;
    setState(() {
      _featured = results[0].data as List<Course>;
      _all = results[1].data as List<Course>;
      _products = (results[2].data as List<Product>).where((p) => p.isPublished).toList();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Destacados primero; si hay menos de 3, se completa con el resto de cursos publicados.
    final featured = [
      ..._featured,
      ..._all.where((c) => !_featured.any((f) => f.id == c.id)),
    ].take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Hero(onKnowMore: () => scrollToSection(_metodoKey)),
        const _Marquee(),
        const _CampaignBanner(),
        const _Promotions(),
        _Intro(onKnowMore: () => scrollToSection(_metodoKey)),
        if (_loading)
          const Spinner(label: 'Cargando clases destacadas...')
        else
          _FeaturedCourses(courses: featured),
        _Method(key: _metodoKey),
        if (!_loading && _products.isNotEmpty) _ShopSection(products: _products.take(Breakpoints.isMobile(context) ? 3 : 6).toList()),
        const _Testimonial(),
        const _Join(),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------

class _Hero extends StatelessWidget {
  const _Hero({required this.onKnowMore});
  final VoidCallback onKnowMore;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final small = Breakpoints.isSmall(context);
    final h1Size = small ? 51.0 : clampVw(context, 50, 6.1, 85);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('Tu espacio para moverte', withLine: true),
        const SizedBox(height: 27),
        EmTitle(
          const [('Tu pasión\n', false), ('por el baile,', true), ('\nen un solo lugar.', false)],
          size: h1Size,
          height: 0.95,
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 350),
          child: Text(
            'Aprende, mejora y disfruta del baile desde donde estés. Clases que te invitan a volver a ti.',
            style: AppText.sans(size: 14, color: AppColors.muted, height: 1.8),
          ),
        ),
        const SizedBox(height: 34),
        Wrap(
          spacing: 26,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MoveaButton(
              label: 'Explora las clases',
              icon: LucideIcons.arrowDownRight,
              variant: MoveaButtonVariant.dark,
              onPressed: () => context.go('/catalog'),
            ),
            _PlayLink(label: 'Conoce Movea', onTap: onKnowMore),
          ],
        ),
        SizedBox(height: mobile ? 40 : 62),
        Row(
          children: [
            const _AvatarStack(),
            const SizedBox(width: 12),
            Flexible(
              child: Text('+2.000 personas ya bailan con nosotras',
                  style: AppText.sans(size: 10, color: AppColors.mutedSoft)),
            ),
          ],
        ),
      ],
    );

    final visual = SizedBox(height: mobile ? 410 : 495, child: _HeroVisual(mobile: mobile, small: small));

    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 60 : 73, bottom: mobile ? 70 : 84),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mobile ? 0 : 620 - 157),
        child: mobile
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 52), visual])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 9, child: copy),
                  SizedBox(width: SectionWrap.widthOf(context) * 0.075),
                  Expanded(flex: 11, child: visual),
                ],
              ),
      ),
    );
  }
}

class _HeroVisual extends StatelessWidget {
  const _HeroVisual({required this.mobile, required this.small});
  final bool mobile;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          // .hero-image-wrap
          Positioned(
            top: 0,
            bottom: 0,
            left: w * (mobile ? 0.05 : 0.08),
            right: w * (mobile ? 0.10 : 0.08),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(170)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const MoveaImage(_imgHero, alignment: Alignment(-0.04, 0)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.3, 1],
                        colors: [Color(0x0855152F), Color(0x723C0E2E)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // .hero-sticker
          Positioned(
            right: mobile ? 0 : -w * 0.01,
            top: h * 0.26,
            child: Transform.rotate(
              angle: 7 * math.pi / 180,
              child: Container(
                width: small ? 125 : 143,
                padding: small
                    ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
                    : const EdgeInsets.symmetric(horizontal: 17, vertical: 22),
                decoration: const BoxDecoration(
                  color: AppColors.roseSticker,
                  boxShadow: [BoxShadow(color: Color(0xFFF2D9E4), offset: Offset(10, 14))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.sparkles, size: 18, color: Colors.white),
                    const SizedBox(height: 20),
                    Text.rich(
                      TextSpan(
                        style: AppText.serif(size: small ? 13 : 15, color: Colors.white, height: 1.35),
                        children: const [
                          TextSpan(text: 'El baile también\nes una forma\n'),
                          TextSpan(
                            text: 'de ser tú.',
                            style: TextStyle(fontStyle: FontStyle.italic, color: Color(0xFFF7CEDD)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // .hero-arch
          Positioned(
            left: w * 0.01,
            bottom: 20,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.7,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFBC6C91)),
                  ),
                ),
              ),
            ),
          ),
          // .vertical-label
          Positioned(
            right: mobile ? -14 : -20,
            bottom: 40,
            child: RotatedBox(
              quarterTurns: 1,
              child: Text(
                'Movea / 01 — DANZA CONSCIENTE',
                style: AppText.sans(size: 8, color: const Color(0xFF9B6279), letterSpacingEm: 0.15),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _PlayLink extends StatelessWidget {
  const _PlayLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 31,
              height: 31,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hovered ? AppColors.cardRose : Colors.transparent,
                border: Border.all(color: const Color(0xFFD7A3BB)),
              ),
              child: const Icon(Icons.play_arrow_rounded, size: 16, color: AppColors.wine),
            ),
            const SizedBox(width: 10),
            Text(label, style: AppText.sans(size: 11, color: AppColors.wine)),
          ],
        ),
      );
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack();

  @override
  Widget build(BuildContext context) {
    const colors = [Color(0xFFD9A8BC), Color(0xFF8F5370), Color(0xFFF0CFDD)];
    return SizedBox(
      width: 21 + 15.0 * 2,
      height: 21,
      child: Stack(
        children: [
          for (var i = 0; i < colors.length; i++)
            Positioned(
              left: i * 15.0,
              child: Container(
                width: 21,
                height: 21,
                decoration: BoxDecoration(
                  color: colors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.background, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Marquee
// ---------------------------------------------------------------------------

class _Marquee extends StatefulWidget {
  const _Marquee();

  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  TextSpan _segment() {
    final word = AppText.sans(size: 11, color: Colors.white, letterSpacingEm: 0.34);
    final star = word.copyWith(color: AppColors.marqueeStar);
    const gap = '      ';
    return TextSpan(children: [
      TextSpan(text: 'BAILA', style: word),
      TextSpan(text: '$gap✦$gap', style: star),
      TextSpan(text: 'CONECTA', style: word),
      TextSpan(text: '$gap✦$gap', style: star),
      TextSpan(text: 'VIVE', style: word),
      TextSpan(text: '$gap✦$gap', style: star),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final segment = _segment();
    final painter = TextPainter(text: segment, textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final segW = painter.width;
    final segH = painter.height;
    painter.dispose();
    final repeats = (MediaQuery.sizeOf(context).width / segW).ceil() + 2;

    return Container(
      color: AppColors.wine,
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: ClipRect(
        child: SizedBox(
          height: segH,
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: double.infinity,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, child) => Transform.translate(offset: Offset(-_ctrl.value * segW, 0), child: child),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (var i = 0; i < repeats; i++) Text.rich(segment, maxLines: 1, softWrap: false)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Intro / Nosotros
// ---------------------------------------------------------------------------

double _h2Size(BuildContext context) => clampVw(context, 41, 5, 66);

class _Intro extends StatelessWidget {
  const _Intro({required this.onKnowMore});
  final VoidCallback onKnowMore;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final title = EmTitle(const [('El cuerpo sabe\n', false), ('el camino.', true)], size: _h2Size(context));
    final copy = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 390),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'En Movea creemos que bailar no es hacerlo perfecto. Es escucharte, habitar tu cuerpo y encontrar una manera más auténtica de expresarte.',
            style: AppText.sans(size: 15, color: AppColors.mutedAlt, height: 1.8),
          ),
          const SizedBox(height: 20),
          TextLink(label: 'Conoce nuestra historia', onTap: onKnowMore),
        ],
      ),
    );

    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 75 : 105, bottom: mobile ? 75 : 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('01 / Una nueva forma de aprender'),
          const SizedBox(height: 38),
          if (mobile)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 35), copy])
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: title),
                SizedBox(width: SectionWrap.widthOf(context) * 0.18),
                Expanded(child: Align(alignment: Alignment.centerLeft, child: copy)),
              ],
            ),
          SizedBox(height: mobile ? 70 : 105),
          const HairLine(),
          const SizedBox(height: 26),
          const _StatsRow(),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final small = Breakpoints.isSmall(context);

    Widget stat(String value, String? suffix, String label) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: value, style: AppText.serif(size: small ? 31 : 43, color: AppColors.wine)),
              if (suffix != null)
                TextSpan(text: suffix, style: AppText.serif(size: 22, color: AppColors.roseStrong)),
            ])),
            Text(label, style: AppText.sans(size: small ? 9 : 10, color: AppColors.mutedLight)),
          ],
        );

    final stats = [
      stat('2k', '+', 'Alumnas en movimiento'),
      stat('14', null, 'Estilos para explorar'),
      stat('4.9', '★', 'Valoración de la comunidad'),
    ];
    final gap = mobile ? 12.0 : 35.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(flex: 10, child: stats[i]),
        ],
        if (!mobile) ...[
          SizedBox(width: gap),
          const Expanded(
            flex: 15,
            child: SizedBox(
              height: 90,
              child: MoveaImage(
                _imgFeet,
                saturation: 0.7,
                alignment: Alignment(0, 0.26),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cursos destacados (sección vino)
// ---------------------------------------------------------------------------

class _FeaturedCourses extends StatelessWidget {
  const _FeaturedCourses({required this.courses});
  final List<Course> courses;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('02 / Elige tu ritmo', light: true),
        const SizedBox(height: 20),
        EmTitle(
          const [('Clases para\n', false), ('sentirte viva.', true)],
          size: _h2Size(context),
          color: Colors.white,
          emColor: AppColors.pinkEm,
        ),
      ],
    );
    final button = OutlineLightButton(label: 'Ver todas las clases', onTap: () => context.go('/catalog'));

    return Container(
      color: AppColors.wineDeep,
      child: SectionWrap(
        padding: EdgeInsets.only(top: mobile ? 75 : 100, bottom: mobile ? 75 : 111),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mobile)
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading, const SizedBox(height: 27), button])
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Flexible(child: heading), const SizedBox(width: 24), button],
              ),
            SizedBox(height: mobile ? 48 : 60),
            if (courses.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Text(
                  'Pronto tendremos nuevas clases destacadas.',
                  style: AppText.serif(size: 18, color: AppColors.pinkEm),
                ),
              )
            else
              CourseGrid(courses: courses),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Método
// ---------------------------------------------------------------------------

class _Method extends StatelessWidget {
  const _Method({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final small = Breakpoints.isSmall(context);

    final image = SizedBox(
      height: small ? 330 : (mobile ? 390 : 520),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          const MoveaImage(_imgClass, saturation: 0.7, alignment: Alignment(-0.16, 0)),
          Positioned(
            right: -22,
            bottom: 0,
            child: RotatedBox(
              quarterTurns: 3,
              child: Text(
                'Movea / Movimiento compartido',
                style: AppText.sans(size: 9, color: const Color(0xFF9E7890), letterSpacingEm: 0.1),
              ),
            ),
          ),
        ],
      ),
    );

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('03 / Nuestro método'),
        const SizedBox(height: 25),
        EmTitle(const [('Aprende a\n', false), ('tu manera.', true)], size: _h2Size(context)),
        const SizedBox(height: 26),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Text(
            'Diseñamos cada clase para que avances con libertad, sin exigencias y con la inspiración de una comunidad que te acompaña.',
            style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.8),
          ),
        ),
        const SizedBox(height: 31),
        for (final b in _benefits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 21,
                  height: 21,
                  decoration: const BoxDecoration(color: AppColors.rose, shape: BoxShape.circle),
                  child: const Icon(LucideIcons.check, size: 14, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Flexible(child: Text(b, style: AppText.sans(size: 12, color: const Color(0xFF6E5260)))),
              ],
            ),
          ),
        const SizedBox(height: 35),
        MoveaButton(label: 'Explorar el catálogo', icon: LucideIcons.arrowRight, onPressed: () => context.go('/catalog')),
      ],
    );

    return SectionWrap(
      padding: EdgeInsets.symmetric(vertical: mobile ? 80 : 120),
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [image, const SizedBox(height: 35), copy])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: image),
                SizedBox(width: SectionWrap.widthOf(context) * 0.11),
                Expanded(child: copy),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tienda (ropa y accesorios)
// ---------------------------------------------------------------------------

class _ShopSection extends StatelessWidget {
  const _ShopSection({required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('04 / Ropa y accesorios'),
        const SizedBox(height: 20),
        EmTitle(const [('Ropa y\n', false), ('accesorios.', true)], size: _h2Size(context)),
      ],
    );
    final link = TextLink(label: 'Ver toda la tienda', onTap: () => context.go('/shop'));

    return SectionWrap(
      padding: const EdgeInsets.only(top: 60, bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mobile)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading, const SizedBox(height: 27), link])
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Flexible(child: heading), const SizedBox(width: 24), link],
            ),
          const SizedBox(height: 40),
          ProductGrid(products: products),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Testimonio
// ---------------------------------------------------------------------------

/// Testimonios reales de alumnas. Con más de uno, el carrusel avanza solo cada pocos segundos
/// y los puntos permiten saltar a cualquiera. Para añadir uno, basta con sumarlo a esta lista.
const _testimonials = <({String quote, String author})>[
  (
    quote: '“Movea me devolvió las ganas de bailar sin pensar en si lo estaba haciendo bien o mal. Ahora bailo para sentirme presente.”',
    author: '— Ana, alumna de Movea',
  ),
];

class _Testimonial extends StatefulWidget {
  const _Testimonial();

  @override
  State<_Testimonial> createState() => _TestimonialState();
}

class _TestimonialState extends State<_Testimonial> {
  static const _interval = Duration(seconds: 6);
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Reinicia la cuenta atrás (también al elegir un punto a mano, para no saltar enseguida).
  void _restartTimer() {
    _timer?.cancel();
    if (_testimonials.length < 2) return;
    _timer = Timer.periodic(_interval, (_) {
      if (mounted) setState(() => _index = (_index + 1) % _testimonials.length);
    });
  }

  void _select(int i) {
    setState(() => _index = i);
    _restartTimer();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final w = MediaQuery.sizeOf(context).width;
    final current = _testimonials[_index];

    return Container(
      color: AppColors.testimonialBg,
      constraints: const BoxConstraints(minHeight: 375),
      child: Stack(
        children: [
          Positioned(
            top: 25,
            left: w * (mobile ? 0.04 : 0.12),
            child: Text('“', style: AppText.serif(size: 110, color: const Color(0xFFCF8DA9), height: 1)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 72, horizontal: w * (mobile ? 0.08 : 0.15)),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 690),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 5; i++)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 2),
                            child: Icon(Icons.star_rounded, size: 17, color: AppColors.rose),
                          ),
                      ],
                    ),
                    const SizedBox(height: 21),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 500),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: Column(
                        key: ValueKey(_index),
                        children: [
                          Text(
                            current.quote,
                            textAlign: TextAlign.center,
                            style: AppText.serif(size: clampVw(context, 23, 3, 34), color: const Color(0xFF5D203A), height: 1.25),
                          ),
                          const SizedBox(height: 17),
                          Text(current.author, style: AppText.sans(size: 10, color: const Color(0xFF9C7184))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 35),
                    if (_testimonials.length > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _testimonials.length; i++)
                            Clickable(
                              onTap: () => _select(i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  width: i == _index ? 18 : 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: i == _index ? AppColors.rose : const Color(0xFFD39BB3),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Únete
// ---------------------------------------------------------------------------

class _Join extends StatelessWidget {
  const _Join();

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final innerWidth = SectionWrap.widthOf(context);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('05 / Tu próximo paso', light: true),
        const SizedBox(height: 21),
        EmTitle(
          const [('Haz espacio para\n', false), ('lo que te mueve.', true)],
          size: mobile ? 46 : _h2Size(context),
          color: Colors.white,
          emColor: AppColors.pinkEmJoin,
        ),
        const SizedBox(height: 17),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: mobile ? 210 : 420),
          child: Text(
            'Descubre una forma más tuya de bailar. Explora el catálogo y encuentra el curso que te espera.',
            style: AppText.sans(size: 13, color: const Color(0xFFDCB8C7), height: 1.6),
          ),
        ),
        SizedBox(height: mobile ? 16 : 18),
        MoveaButton(
          label: 'Explorar clases',
          icon: LucideIcons.arrowRight,
          variant: MoveaButtonVariant.light,
          onPressed: () => context.go('/catalog'),
        ),
      ],
    );

    return SectionWrap(
      padding: EdgeInsets.symmetric(vertical: mobile ? 65 : 100),
      child: Container(
        constraints: const BoxConstraints(minHeight: 360),
        decoration: const BoxDecoration(color: AppColors.wineJoin),
        clipBehavior: Clip.hardEdge,
        child: mobile
            ? Stack(
                children: [
                  const Positioned(right: -85, bottom: -30, child: Opacity(opacity: 0.7, child: _Orbit())),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 54, horizontal: innerWidth * 0.08),
                    child: copy,
                  ),
                ],
              )
            : Padding(
                padding: EdgeInsets.symmetric(vertical: 64, horizontal: innerWidth * 0.08),
                child: Row(
                  children: [
                    Expanded(child: copy),
                    const _Orbit(),
                    SizedBox(width: innerWidth * 0.84 * 0.06),
                  ],
                ),
              ),
      ),
    );
  }
}

/// `.join-orbit` — círculos concéntricos, uno discontinuo, texto y estrella.
class _Orbit extends StatelessWidget {
  const _Orbit();

  @override
  Widget build(BuildContext context) {
    const size = 235.0;
    return SizedBox(
      width: size + 32,
      height: size + 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const CustomPaint(size: Size(size + 32, size + 32), painter: _DashedCirclePainter(color: Color(0xFF9D4B70))),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFB36687))),
          ),
          Container(
            width: size - 48,
            height: size - 48,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF9D4B70))),
          ),
          Text('✦', style: AppText.sans(size: 43, color: const Color(0xFFEFBBD0))),
          Positioned(
            top: 16 - 3,
            child: Container(
              color: AppColors.wineJoin,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'MOVE · FEEL · LIVE · MOVE · FEEL · LIVE ·',
                style: AppText.sans(size: 8, color: const Color(0xFFEFBBD0), letterSpacingEm: 0.18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final radius = size.width / 2 - 0.5;
    final center = Offset(size.width / 2, size.height / 2);
    const dashes = 90;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) => oldDelegate.color != color;
}

// ---------------------------------------------------------------------------
// Banner de campaña
// ---------------------------------------------------------------------------

/// Banner de la campaña "Tu ritmo, tu espacio, tu movimiento". Toda la pieza lleva al catálogo.
class _CampaignBanner extends StatelessWidget {
  const _CampaignBanner();

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 28 : 50),
      child: Semantics(
        button: true,
        label: 'Tu ritmo, tu espacio, tu movimiento. Explora nuestras clases',
        child: Clickable(
          onTap: () => context.go('/catalog'),
          child: Image.asset(
            'assets/images/campaign_banner.png',
            fit: BoxFit.fitWidth,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Promociones (textos, colores y precios los edita administración)
// ---------------------------------------------------------------------------

class _Promotions extends StatelessWidget {
  const _Promotions();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<PromoController>().settings;
    final auth = context.watch<AuthController>();
    final library = context.watch<LibraryController>();
    // Cada promoción es de una sola vez: quien ya la usó deja de verla. Las visitas ven ambas.
    final loggedIn = auth.isLoggedIn;
    final cards = [
      if (settings.freeCard.enabled && (!loggedIn || (library.loaded && library.firstFreeEligible))) settings.freeCard,
      if (settings.monthCard.enabled && (!loggedIn || (library.loaded && library.firstMonthEligible))) settings.monthCard,
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    final mobile = Breakpoints.isMobile(context);
    final price = formatPrice(settings.firstMonthCents);
    final widgets = [
      for (final c in cards) PromoCard(config: c, firstMonthPrice: price, onTap: () => context.go(c.link)),
    ];
    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 60 : 90, bottom: mobile ? 20 : 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Promociones'),
          const SizedBox(height: 28),
          if (mobile || widgets.length == 1)
            Column(children: [
              for (var i = 0; i < widgets.length; i++) ...[if (i > 0) const SizedBox(height: 16), widgets[i]],
            ])
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [Expanded(child: widgets[0]), const SizedBox(width: 20), Expanded(child: widgets[1])],
              ),
            ),
        ],
      ),
    );
  }
}
