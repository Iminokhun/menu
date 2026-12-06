/// Сайт кафе: страница заведения на его собственном домене.
///
/// Чем отличается от `seo.dart`: тот отдаёт поисковикам голый текст меню,
/// одинаково для всех кафе. Здесь — лицо заведения: первый экран, рассказ
/// о кухне, блюда с фото, залы с адресами и часами, кнопка в настоящее
/// меню. Данные те же, из базы: кафе поменяло часы в админке — сайт
/// поменялся сам, править нечего.
///
/// Почему обычный HTML, а не Flutter: меню рисует всё на холсте, и
/// страница весит мегабайты до первой буквы, а в поиске у неё нет текста
/// (ровно поэтому и появился seo.dart). Сайт, который ищут в Google и
/// открывают с телефона на слабой связи, должен приходить целиком за
/// десятки килобайт.
///
/// Оформление — мавританская Андалусия, от которой у кафе имя: подковные
/// арки, плетёнка-зеллидж фоном, золото и изумруд по тёмному.
library;

import 'dart:convert';

/// Адрес страницы на общем домене платформы. На своём домене кафе та же
/// страница открывается просто по «/» (см. bin/server.dart)
String cafeSitePath(String slug) => '/site/${Uri.encodeComponent(slug)}';

/// Пути сайта кафе, которые отдаёт сервер, а не приложение Flutter
bool isCafeSitePath(String path) => path == 'site' || path.startsWith('site/');

// Как стандартный, но без «/» → «&#47;»: адреса в ссылках остаются чистыми
const _html = HtmlEscape(
  HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
);

String _e(Object? v) => _html.convert('${v ?? ''}');

String _str(Map m, String key) => (m[key] as String?) ?? '';

/// Цена без лишних нулей: 350.0 → «350»
String _price(Object? v) {
  final n = (v as num?) ?? 0;
  return n == n.truncateToDouble() ? '${n.toInt()}' : n.toStringAsFixed(2);
}

/// Уменьшенная копия фото: сервер отдаёт её вдвое легче оригинала из 1С.
/// Чужие адреса не трогаем — копии делает только наш сервер
String _thumb(String url) =>
    url.contains('/uploads/') && !url.contains('?') ? '$url?w=800' : url;

/// Телефон для ссылки `tel:`: цифры и ведущий плюс, остальное прочь
String _tel(String phone) => phone.replaceAll(RegExp(r'[^\d+]'), '');

/// Первая фраза описания — для подписи под названием, если слогана нет
String _firstLine(String text) {
  final t = text.trim();
  if (t.isEmpty) return '';
  final end = t.indexOf(RegExp(r'[.!?]\s'));
  return end > 20 ? t.substring(0, end + 1) : t;
}

/// Страница заведения.
///
/// [branches] — только включённые залы, [dishes] — блюда с фотографиями
/// (без фото плитка превратилась бы в список названий, ради которого
/// незачем уходить с меню).
String cafeSite({
  required String base,
  required String path,
  required Map<String, Object?> cafe,
  required List<Map<String, Object?>> branches,
  required List<Map<String, Object?>> dishes,
}) {
  final name = _str(cafe, 'name');
  final about = _str(cafe, 'description');
  final logo = _str(cafe, 'logo_url');
  final cover = _str(cafe, 'cover_url');
  final first = branches.isEmpty ? null : branches.first;
  final slogan = first == null ? '' : _str(first, 'slogan');
  final tagline = slogan.isNotEmpty ? slogan : _firstLine(about);
  final menuLink = first == null
      ? '/'
      : '/?branch=${Uri.encodeComponent(_str(first, 'slug'))}';
  final phone = branches
      .map((b) => _str(b, 'phone'))
      .firstWhere((p) => p.isNotEmpty, orElse: () => '');
  final wa = branches
      .map((b) => _str(b, 'order_whatsapp'))
      .firstWhere((w) => w.isNotEmpty, orElse: () => '');
  final address = first == null ? '' : _str(first, 'address');

  final body = StringBuffer()
    ..write(
      _hero(
        name: name,
        tagline: tagline,
        logo: logo,
        cover: cover,
        menuLink: menuLink,
        phone: phone,
      ),
    )
    ..write(_about(about))
    ..write(_dishes(dishes, menuLink))
    ..write(_places(branches));

  return _page(
    base: base,
    path: path,
    title: branches.length == 1 && address.isNotEmpty
        ? '$name — $address'
        : name,
    description: about.isNotEmpty
        ? _firstLine(about)
        : 'Меню, адреса и часы работы — $name',
    image: cover,
    jsonLd: _jsonLd(base: base, name: name, about: about, branches: branches),
    body: body.toString(),
    footer: _footer(name: name, phone: phone, whatsapp: wa),
  );
}

// ------------------------------------------------------------- куски

String _hero({
  required String name,
  required String tagline,
  required String logo,
  required String cover,
  required String menuLink,
  required String phone,
}) {
  final shade = cover.isEmpty
      ? ''
      : '<div class="cover" style="background-image:url(${_e(_thumb(cover))})"></div>';
  final crest = logo.isEmpty
      ? _lamp()
      : '<div class="crest"><img src="${_e(_thumb(logo))}" alt="" '
            'width="96" height="96"></div>';
  return '''
<header class="hero">
$shade
<div class="hero-in">
$crest
<h1>${_e(name)}</h1>
${tagline.isEmpty ? '' : '<p class="tagline">${_e(tagline)}</p>'}
<div class="cta">
<a class="btn" href="${_e(menuLink)}">Открыть меню</a>
${phone.isEmpty ? '' : '<a class="btn ghost" href="tel:${_e(_tel(phone))}">Позвонить</a>'}
</div>
</div>
</header>
''';
}

/// Звезда вместо логотипа: пустое место на первом экране выглядит
/// недоделкой, а звезда — та же, что в узоре под ногами
String _lamp() => '''
<div class="crest"><svg viewBox="0 0 64 64" width="64" height="64" aria-hidden="true">
<path d="M32 4 39 18 54 11 47 26 62 32 47 38 54 53 39 46 32 60 25 46 10 53 17 38 2 32 17 26 10 11 25 18Z"
fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/>
<circle cx="32" cy="32" r="9" fill="none" stroke="currentColor" stroke-width="1.2"/>
</svg></div>''';

String _about(String text) {
  if (text.trim().isEmpty) return '';
  final paragraphs = text
      .split(RegExp(r'\n\s*\n'))
      .where((p) => p.trim().isNotEmpty)
      .map((p) => '<p>${_e(p.trim())}</p>')
      .join();
  return '''
<section class="about rv">
${_divider()}
$paragraphs
</section>
''';
}

String _dishes(List<Map<String, Object?>> dishes, String menuLink) {
  if (dishes.isEmpty) return '';
  final cards = StringBuffer();
  for (final d in dishes) {
    final dishName = _str(d, 'name');
    cards.write(
      '<li class="dish rv">'
      '<span class="shot"><img src="${_e(_thumb(_str(d, 'image_url')))}" '
      'alt="${_e(dishName)}" loading="lazy" width="330" height="440"></span>'
      '<span class="dish-name">${_e(dishName)}</span>'
      '<span class="dish-price">${_e(_price(d['price']))} с.</span>'
      '</li>',
    );
  }
  return '''
<section class="plates">
<h2 class="rv">Из меню</h2>
<ul class="dishes">$cards</ul>
<p class="more rv"><a class="btn ghost" href="${_e(menuLink)}">Всё меню с ценами</a></p>
</section>
''';
}

String _places(List<Map<String, Object?>> branches) {
  if (branches.isEmpty) return '';
  final cards = StringBuffer();
  for (final b in branches) {
    final slug = _str(b, 'slug');
    final address = _str(b, 'address');
    final hours = _str(b, 'hours');
    final phone = _str(b, 'phone');
    final map = _str(b, 'map_url');
    final facts = StringBuffer();
    if (hours.isNotEmpty) {
      facts.write('<li class="hours">${_e(hours)}</li>');
    }
    if (phone.isNotEmpty) {
      facts.write(
        '<li class="tel"><a href="tel:${_e(_tel(phone))}">${_e(phone)}</a></li>',
      );
    }
    if (map.isNotEmpty) {
      facts.write(
        '<li class="map"><a href="${_e(map)}" target="_blank" '
        'rel="noopener">Показать на карте</a></li>',
      );
    }
    cards.write(
      '<li class="place rv">'
      '<h3>${_e(_str(b, 'name'))}</h3>'
      '${address.isEmpty ? '' : '<p class="addr">${_e(address)}</p>'}'
      '${facts.isEmpty ? '' : '<ul class="facts">$facts</ul>'}'
      '<a class="btn small" href="/?branch=${_e(Uri.encodeComponent(slug))}">'
      'Меню этого зала</a>'
      '</li>',
    );
  }
  return '''
<section class="places">
<h2 class="rv">${branches.length == 1 ? 'Как нас найти' : 'Наши залы'}</h2>
<ul class="place-list">$cards</ul>
</section>
''';
}

String _footer({
  required String name,
  required String phone,
  required String whatsapp,
}) {
  final links = StringBuffer();
  if (whatsapp.isNotEmpty) {
    links.write(
      '<a href="https://wa.me/${_e(whatsapp)}" target="_blank" '
      'rel="noopener">WhatsApp</a>',
    );
  }
  if (phone.isNotEmpty) {
    links.write('<a href="tel:${_e(_tel(phone))}">${_e(phone)}</a>');
  }
  return '''
${_divider()}
<p class="sign">${_e(name)}</p>
${links.isEmpty ? '' : '<p class="links">$links</p>'}
<p class="by"><a href="/kafe">Меню работает на menu.kg</a></p>
''';
}

/// Золотая линия со звездой посередине — разделитель между разделами
String _divider() => '''
<div class="divider" aria-hidden="true"><svg viewBox="0 0 240 28" width="240" height="28">
<path d="M4 14H96M144 14H236" stroke="currentColor" stroke-width="1" opacity=".45"/>
<path d="M120 3 121.8 9.8 127.8 6.2 124.3 12.2 131 14 124.3 15.8 127.8 21.8 121.8 18.3 120 25 118.2 18.3 112.2 21.8 115.8 15.8 109 14 115.8 12.2 112.2 6.2 118.2 9.8Z"
fill="currentColor" opacity=".8"/>
</svg></div>''';

/// Карточка заведения для поисковика: название, адреса, телефоны.
/// Google показывает по ней адрес и часы прямо в выдаче
String _jsonLd({
  required String base,
  required String name,
  required String about,
  required List<Map<String, Object?>> branches,
}) {
  final items = [
    for (final b in branches)
      {
        '@context': 'https://schema.org',
        '@type': 'Restaurant',
        'name': _str(b, 'name').isEmpty ? name : _str(b, 'name'),
        if (about.isNotEmpty) 'description': _firstLine(about),
        if (_str(b, 'address').isNotEmpty)
          'address': {
            '@type': 'PostalAddress',
            'streetAddress': _str(b, 'address'),
          },
        if (_str(b, 'phone').isNotEmpty) 'telephone': _str(b, 'phone'),
        if (_str(b, 'hours').isNotEmpty) 'openingHours': _str(b, 'hours'),
        'url': '$base/?branch=${Uri.encodeComponent(_str(b, 'slug'))}',
      },
  ];
  return jsonEncode(items.length == 1 ? items.first : items);
}

/// JSON внутри <script>: каждый «<» записывается юникод-кодом — тогда
/// название блюда вроде «</script>» не закроет тег раньше времени
String _safeJson(String json) => json.replaceAll('<', _ltEscape);

/// Юникод-код «<» для JSON. Собран из двух частей: целиком такую запись
/// некоторые инструменты при правке превращают обратно в «<»
const _ltEscape = r'\u' '003c';

// ------------------------------------------------------------ оболочка

String _page({
  required String base,
  required String path,
  required String title,
  required String description,
  required String body,
  required String footer,
  String image = '',
  String? jsonLd,
}) {
  final canonical = '$base$path';
  return '''<!DOCTYPE html>
<html lang="ru">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_e(title)}</title>
<meta name="description" content="${_e(description)}">
<meta name="theme-color" content="#0a1411">
<link rel="canonical" href="${_e(canonical)}">
<meta property="og:type" content="website">
<meta property="og:title" content="${_e(title)}">
<meta property="og:description" content="${_e(description)}">
<meta property="og:url" content="${_e(canonical)}">
${image.isEmpty ? '' : '<meta property="og:image" content="${_e(image)}">'}
<link rel="icon" type="image/png" href="/favicon.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:wght@400;600;700&display=swap">
${jsonLd == null ? '' : '<script type="application/ld+json">${_safeJson(jsonLd)}</script>'}
<style>$_css</style>
</head>
<body>
<svg class="defs" aria-hidden="true"><defs>
<clipPath id="arch" clipPathUnits="objectBoundingBox">
<path d="M0,1 L0,0.375 A0.5,0.375 0 0 1 1,0.375 L1,1 Z"/>
</clipPath>
</defs></svg>
$body
<footer>$footer</footer>
$_reveal
</body>
</html>
''';
}

/// Появление разделов при прокрутке. Без скрипта всё видно сразу:
/// прятать содержимое до работы JS — верный способ показать пустую
/// страницу тому, у кого он не выполнился
const _reveal = '''
<script>
(function(){
  var m = window.matchMedia('(prefers-reduced-motion: reduce)');
  if (m.matches || !('IntersectionObserver' in window)) return;
  document.documentElement.classList.add('js');
  var io = new IntersectionObserver(function(entries){
    entries.forEach(function(e){
      if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); }
    });
  }, {rootMargin: '0px 0px -8% 0px'});
  document.querySelectorAll('.rv').forEach(function(el){ io.observe(el); });
})();
</script>''';

/// Плетёнка-зеллидж фоном: ромб, диагонали и круги сходятся на стыках
/// плитки, поэтому узор бесшовный
const _tile =
    "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' "
    "width='64' height='64' viewBox='0 0 64 64'%3E%3Cg fill='none' "
    "stroke='%23c9a227' stroke-opacity='0.14' stroke-width='1'%3E"
    "%3Cpath d='M32 0 64 32 32 64 0 32Z'/%3E"
    "%3Cpath d='M0 0 64 64M64 0 0 64'/%3E%3Ccircle cx='32' cy='32' r='13'/%3E"
    "%3Ccircle cx='0' cy='0' r='6'/%3E%3Ccircle cx='64' cy='0' r='6'/%3E"
    "%3Ccircle cx='0' cy='64' r='6'/%3E%3Ccircle cx='64' cy='64' r='6'/%3E"
    '%3C/g%3E%3C/svg%3E")';

const _css =
    '''
:root{
  --bg:#0a1411; --surface:#10201a;
  --gold:#c9a227; --gold-soft:#e8d08b; --cream:#f4ece0; --muted:#a2988a;
}
*{box-sizing:border-box}
html{scroll-behavior:smooth}
body{
  margin:0; background:var(--bg); color:var(--cream);
  font:16px/1.65 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;
  -webkit-font-smoothing:antialiased;
  background-image:$_tile;
  background-size:64px 64px;
}
/* Узор не должен спорить с текстом: он почти не виден, он просто не даёт
   фону быть плоским */
body::before{
  content:""; position:fixed; inset:0; pointer-events:none; z-index:-1;
  background:radial-gradient(120% 90% at 50% 0%,transparent 0%,var(--bg) 80%);
}
.defs{position:absolute;width:0;height:0}
a{color:var(--gold-soft)}
h1,h2,h3,.sign{font-family:"Cormorant Garamond",Georgia,serif;font-weight:600;letter-spacing:.01em}
h1{font-size:clamp(40px,11vw,76px);line-height:1.02;margin:14px 0 10px;text-wrap:balance}
h2{font-size:clamp(26px,6vw,38px);margin:0 0 22px;text-align:center;color:var(--gold-soft)}
h3{font-size:24px;margin:0 0 4px}
p{text-wrap:pretty}
section{max-width:1040px;margin:0 auto;padding:54px 18px}

/* ---------- первый экран ---------- */
.hero{position:relative;min-height:86svh;display:grid;place-items:center;
  padding:64px 18px 72px;text-align:center;overflow:hidden}
.cover{position:absolute;inset:0;background-size:cover;background-position:center;
  opacity:.42;filter:saturate(.85)}
.hero::after{content:"";position:absolute;inset:0;pointer-events:none;
  background:linear-gradient(180deg,rgba(7,18,16,.5) 0%,rgba(7,18,16,.3) 38%,var(--bg) 100%)}
.hero-in{position:relative;z-index:1;max-width:760px}
.crest{width:112px;height:112px;margin:0 auto;display:grid;place-items:center;
  border:1px solid rgba(201,162,39,.55);border-radius:50%;color:var(--gold);
  background:rgba(7,18,16,.45);box-shadow:0 0 0 7px rgba(201,162,39,.09)}
.crest img{border-radius:50%;object-fit:cover;width:96px;height:96px}
.tagline{margin:0 auto;max-width:34em;color:var(--muted);font-size:clamp(16px,4vw,19px)}
.cta{display:flex;flex-wrap:wrap;gap:12px;justify-content:center;margin-top:30px}

.btn{display:inline-block;text-decoration:none;font-weight:700;font-size:15px;
  letter-spacing:.04em;padding:14px 26px;border-radius:999px;
  background:linear-gradient(180deg,var(--gold-soft),var(--gold));color:#1b1403;
  border:1px solid rgba(232,208,139,.6);transition:transform .15s ease,box-shadow .15s ease}
.btn:hover{transform:translateY(-1px);box-shadow:0 8px 24px rgba(201,162,39,.25)}
.btn.ghost{background:transparent;color:var(--gold-soft);
  border:1px solid rgba(201,162,39,.5)}
.btn.small{padding:11px 20px;font-size:14px}

/* ---------- о кафе ---------- */
.about{max-width:760px;text-align:center}
.about p{margin:0 0 14px;font-size:clamp(16px,4.2vw,19px);color:#e6ddcd}
.divider{display:flex;justify-content:center;color:var(--gold);margin:0 0 26px}
.divider svg{max-width:100%;height:auto}

/* ---------- блюда ---------- */
.dishes{list-style:none;margin:0;padding:0;display:grid;gap:26px 18px;
  grid-template-columns:repeat(auto-fit,minmax(150px,1fr))}
.dish{display:grid;justify-items:center;text-align:center;gap:2px}
.shot{display:block;width:100%;aspect-ratio:3/4;background:var(--surface);
  -webkit-clip-path:url(#arch);clip-path:url(#arch)}
.shot img{width:100%;height:100%;object-fit:cover;display:block}
.dish-name{font-family:"Cormorant Garamond",Georgia,serif;font-size:21px;
  margin-top:12px;line-height:1.2;min-height:2.4em;display:flex;
  align-items:center;justify-content:center}
.dish-price{color:var(--gold-soft);font-weight:700;font-variant-numeric:tabular-nums}
.more{text-align:center;margin:34px 0 0}

/* ---------- залы ---------- */
.place-list{list-style:none;margin:0;padding:0;display:grid;gap:18px;
  grid-template-columns:repeat(auto-fit,minmax(280px,1fr))}
.place{background:rgba(16,32,26,.72);border:1px solid rgba(201,162,39,.22);
  border-radius:20px;padding:26px 24px 24px}
.addr{margin:0 0 10px;color:#e6ddcd}
.facts{list-style:none;margin:0 0 18px;padding:0;color:var(--muted);font-size:15px}
.facts li{padding-left:24px;position:relative;margin:5px 0}
.facts li::before{position:absolute;left:0;opacity:.75}
.facts .hours::before{content:"\\1F554"}
.facts .tel::before{content:"\\260E"}
.facts .map::before{content:"\\1F4CD"}
.facts a{text-decoration:none;border-bottom:1px solid rgba(232,208,139,.35)}

/* ---------- подвал ---------- */
footer{max-width:1040px;margin:0 auto;padding:10px 18px 56px;text-align:center}
.sign{font-size:30px;margin:0 0 6px;color:var(--gold-soft)}
.links{margin:0 0 14px;display:flex;gap:18px;justify-content:center;flex-wrap:wrap}
.by{margin:0;font-size:13px;color:#6f685c}
.by a{color:inherit;text-decoration:none}

/* ---------- появление при прокрутке ---------- */
.js .rv{opacity:0;transform:translateY(14px);
  transition:opacity .6s ease,transform .6s ease}
.js .rv.in{opacity:1;transform:none}

@media (min-width:720px){
  section{padding:76px 24px}
  .dishes{gap:34px 24px}
}
''';
