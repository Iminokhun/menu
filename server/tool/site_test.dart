// Проверка сайта кафе: страница собирается из базы, чужое не
// подставляется, выключенное кафе её не отдаёт.
// Запуск: dart run tool/site_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:menu_server/api.dart';
import 'package:menu_server/auth.dart';
import 'package:menu_server/db.dart';
import 'package:menu_server/security.dart';
import 'package:menu_server/site.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';

var failures = 0;

void expect(String what, bool ok, [Object? info]) {
  stdout.writeln('${ok ? 'OK  ' : 'FAIL'} $what${ok ? '' : '  → $info'}');
  if (!ok) failures++;
}

const _base = 'https://andalus.kg';

Map<String, Object?> _cafe({
  String name = 'Андалус',
  String about = 'Восточная кухня на углях.',
  String cover = '',
  String logo = '',
}) => {
  'name': name,
  'description': about,
  'cover_url': cover,
  'logo_url': logo,
};

Map<String, Object?> _branch({
  String slug = 'center',
  String name = 'Андалус — Центр',
  String slogan = '',
  String address = 'ул. Киевская 95',
  String hours = '10:00 — 23:00',
  String phone = '+996 555 11-22-33',
  String map = 'https://2gis.kg/x',
  String whatsapp = '',
}) => {
  'slug': slug,
  'name': name,
  'slogan': slogan,
  'address': address,
  'hours': hours,
  'phone': phone,
  'map_url': map,
  'order_whatsapp': whatsapp,
};

String _page({
  Map<String, Object?>? cafe,
  List<Map<String, Object?>>? branches,
  List<Map<String, Object?>> dishes = const [],
  String path = '/',
}) => cafeSite(
  base: _base,
  path: path,
  cafe: cafe ?? _cafe(),
  branches: branches ?? [_branch()],
  dishes: dishes,
);

void _seed(Database db) {
  db.execute(
    "insert into cafes (id, name, description, is_active, max_branches, "
    "plan, paid_until) values ('cafe-1', 'Андалус', "
    "'Кухня Магриба & Востока', 1, 5, 'lifetime', '')",
  );
  db.execute(
    "insert into cafes (id, name, is_active, max_branches, plan, paid_until) "
    "values ('cafe-off', 'Закрытое', 0, 5, 'lifetime', '')",
  );
  db.execute(
    "insert into cafes (id, name, is_active, max_branches, plan, paid_until) "
    "values ('cafe-debt', 'Должник', 1, 5, 'paid', '2020-01-01')",
  );
  db.execute(
    "insert into branches (id, cafe_id, slug, name, address, hours, phone, "
    "is_active, sort_order) values ('b1', 'cafe-1', 'center', 'Центр', "
    "'ул. Киевская 95', '10:00 — 23:00', '+996 555 11-22-33', 1, 1)",
  );
  db.execute(
    "insert into branches (id, cafe_id, slug, name, is_active, sort_order) "
    "values ('b2', 'cafe-1', 'monte', 'Монте', 1, 2)",
  );
  db.execute(
    "insert into branches (id, cafe_id, slug, name, is_active) values "
    "('b3', 'cafe-1', 'closed', 'Закрытый зал', 0)",
  );
  db.execute(
    "insert into branches (id, cafe_id, slug, name, is_active) values "
    "('b4', 'cafe-off', 'hidden', 'Зал', 1)",
  );
  db.execute(
    "insert into branches (id, cafe_id, slug, name, is_active) values "
    "('b5', 'cafe-debt', 'debt', 'Зал', 1)",
  );
  db.execute(
    "insert into categories (id, branch_id, name) values "
    "('cat1', 'b1', 'Горячее')",
  );
  db.execute(
    "insert into products (id, branch_id, category_id, name, price, "
    "image_url, is_visible) values ('p1', 'b1', 'cat1', 'Лагман', 420, "
    "'/uploads/cafe-1/lagman.jpg', 1)",
  );
  db.execute(
    "insert into products (id, branch_id, category_id, name, price, "
    "image_url, is_visible) values ('p2', 'b1', 'cat1', 'Без снимка', 300, "
    "'', 1)",
  );
  db.execute(
    "insert into products (id, branch_id, category_id, name, price, "
    "image_url, is_visible) values ('p3', 'b1', 'cat1', 'Спрятанное', 300, "
    "'/uploads/cafe-1/hidden.jpg', 0)",
  );
}

Future<void> main() async {
  // --- Страница как текст: ничего лишнего и ничего чужого ---
  final full = _page(
    branches: [_branch(slogan: 'Угли & пряности', whatsapp: '996555112233')],
    dishes: [
      {
        'name': 'Лагман <по-андалусски>',
        'price': 420.0,
        'image_url': '/uploads/cafe-1/l.jpg',
      },
      {'name': 'Чай', 'price': 120.5, 'image_url': '/uploads/cafe-1/t.jpg'},
    ],
  );

  expect('название кафе на странице', full.contains('Андалус'));
  expect(
    'угловые скобки в названии блюда экранированы',
    !full.contains('<по-андалусски>') &&
        full.contains('&lt;по-андалусски&gt;'),
  );
  expect(
    'амперсанд в слогане экранирован',
    full.contains('Угли &amp; пряности'),
  );
  expect(
    'цена без лишних нулей, дробная — с ними',
    full.contains('420 с.') && full.contains('120.50 с.'),
  );
  expect(
    'кнопка ведёт в меню филиала',
    full.contains('href="/?branch=center"'),
  );
  expect(
    'телефон для звонка без пробелов и дефисов',
    full.contains('href="tel:+996555112233"'),
  );
  expect('WhatsApp в подвале', full.contains('https://wa.me/996555112233'));
  expect(
    'canonical — свой домен, а не платформа',
    full.contains('<link rel="canonical" href="https://andalus.kg/">'),
  );
  expect(
    'фото блюда просится уменьшенным',
    full.contains('/uploads/cafe-1/l.jpg?w=800'),
  );

  // Текст виден без скрипта: разделы прячет только класс .js, который
  // ставит сам скрипт. Иначе у гостя без JS страница была бы пустой
  expect(
    'содержимое не спрятано до работы скрипта',
    '.js .rv{opacity:0'.allMatches(full).length ==
        '.rv{opacity:0'.allMatches(full).length,
  );

  final lonely = _page(branches: [], dishes: []);
  expect(
    'без залов — ни раздела залов, ни битой ссылки',
    !lonely.contains('Как нас найти') &&
        !lonely.contains('Наши залы') &&
        lonely.contains('href="/"'),
  );
  expect('без блюд — нет раздела «Из меню»', !lonely.contains('Из меню'));

  final one = _page();
  expect(
    'один зал — заголовок с адресом и раздел «Как нас найти»',
    one.contains('<title>Андалус — ул. Киевская 95</title>') &&
        one.contains('Как нас найти'),
  );
  final two = _page(branches: [_branch(), _branch(slug: 'monte')]);
  expect(
    'два зала — заголовок без адреса и раздел «Наши залы»',
    two.contains('<title>Андалус</title>') && two.contains('Наши залы'),
  );

  // Закрывающий тег внутри JSON-LD закрыл бы <script> раньше времени
  final evil = _page(
    cafe: _cafe(about: 'Кухня </script><b>жульё</b>. Приходите.'),
  );
  expect(
    'закрывающий тег внутри JSON-LD обезврежен',
    !evil.contains('</script><b>жульё'),
  );

  expect(
    'путь сайта на общем домене',
    cafeSitePath('andalus') == '/site/andalus' &&
        isCafeSitePath('site/andalus') &&
        !isCafeSitePath('sitemap.xml'),
  );

  // --- Через сервер: берётся из базы, выключенное не отдаётся ---
  final dir = Directory.systemTemp.createTempSync('menu_site_');
  try {
    final db = openDb('${dir.path}/menu.db');
    _seed(db);
    final api = Api(
      db,
      uploadsDir: dir.path,
      defaultCountryCode: '996',
      reviewIpLimiter: SlidingWindowLimiter(
        max: 1000,
        window: const Duration(minutes: 10),
      ),
      reviewBranchLimiter: SlidingWindowLimiter(
        max: 1000,
        window: const Duration(minutes: 10),
      ),
    );
    final app = const Pipeline()
        .addMiddleware(errorHandler())
        .addHandler(api.router.call);

    Future<(int, String, String?)> get(String path) async {
      final res = await app(
        Request('GET', Uri.parse('https://andalus.kg$path')),
      );
      return (res.statusCode, await res.readAsString(), res.headers['content-type']);
    }

    var (status, body, type) = await get('/site/center');
    expect('сайт отдаётся', status == 200, status);
    expect('отдаётся как HTML', type?.contains('text/html') ?? false, type);
    expect('название кафе из базы', body.contains('Андалус'));
    expect(
      'описание из базы, с экранированием',
      body.contains('Кухня Магриба &amp; Востока'),
    );
    expect(
      'показаны все включённые залы кафе, а не только из адреса',
      body.contains('>Центр<') && body.contains('>Монте<'),
    );
    expect('выключенный зал не показан', !body.contains('Закрытый зал'));
    expect('блюдо с фото показано', body.contains('Лагман'));
    expect(
      'блюдо без фото и спрятанное не показаны',
      !body.contains('Без снимка') && !body.contains('Спрятанное'),
    );

    (status, body, type) = await get('/site/monte');
    expect(
      'сайт открывается по адресу любого зала кафе',
      status == 200 && body.contains('Андалус'),
      status,
    );

    for (final (what, path) in [
      ('чужого адреса нет', '/site/нет-такого'),
      ('выключенный зал сайт не открывает', '/site/closed'),
      ('выключенное кафе сайт не отдаёт', '/site/hidden'),
      ('кафе с кончившейся оплатой сайт не отдаёт', '/site/debt'),
    ]) {
      final (s, _, _) = await get(path);
      expect(what, s == 404, s);
    }

    // --- Свой домен кафе ---
    db.execute(
      "insert into users (id, login, password_hash, role) values "
      "('u1', 'root', 'x', 'superadmin')",
    );
    final boss = createSession(db, 'u1');

    Future<(int, Map<String, Object?>)> patch(
      String path,
      Map<String, Object?> body,
    ) async {
      final res = await app(
        Request(
          'PATCH',
          Uri.parse('https://menu.example.kg$path'),
          body: jsonEncode(body),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer $boss',
          },
        ),
      );
      final text = await res.readAsString();
      final decoded = text.isEmpty ? {} : jsonDecode(text);
      return (
        res.statusCode,
        decoded is Map
            ? Map<String, Object?>.from(decoded)
            : <String, Object?>{},
      );
    }

    String domainOf(String id) =>
        db.select('select site_domain from cafes where id = ?', [
              id,
            ]).first['site_domain']
            as String;

    var (code, _) = await patch('/api/super/cafes/cafe-1', {
      'site_domain': 'https://WWW.Andalus.KG/menu',
    });
    expect(
      'домен приводится к виду andalus.kg',
      code == 200 && domainOf('cafe-1') == 'andalus.kg',
      '$code ${domainOf('cafe-1')}',
    );

    (code, _) = await patch('/api/super/cafes/cafe-debt', {
      'site_domain': 'andalus.kg',
    });
    expect(
      'чужой домен второму кафе не отдаётся',
      code == 409 && domainOf('cafe-debt') == '',
      code,
    );

    (code, _) = await patch('/api/super/cafes/cafe-debt', {
      'site_domain': 'не домен',
    });
    expect('мусор вместо домена не принимается', code == 400, code);

    var siteByHost = api.cafeSiteByHost(
      Request('GET', Uri.parse('https://andalus.kg/')),
      'andalus.kg',
    );
    expect(
      'по домену кафе собирается его сайт',
      siteByHost != null && siteByHost.contains('Андалус'),
    );
    expect(
      'и по тому же домену с www',
      api.cafeSiteByHost(
            Request('GET', Uri.parse('https://www.andalus.kg/')),
            'www.andalus.kg',
          ) !=
          null,
    );
    expect(
      'чужой домен сайта не даёт',
      api.cafeSiteByHost(
            Request('GET', Uri.parse('https://chuzhoe.kg/')),
            'chuzhoe.kg',
          ) ==
          null,
    );
    expect(
      'пустой Host сайта не даёт: иначе его получил бы кафе с пустым полем',
      api.cafeSiteByHost(Request('GET', Uri.parse('https://x/')), '') == null,
    );

    (code, _) = await patch('/api/super/cafes/cafe-1', {'site_domain': ''});
    expect(
      'домен можно убрать',
      code == 200 &&
          domainOf('cafe-1') == '' &&
          api.cafeSiteByHost(
                Request('GET', Uri.parse('https://andalus.kg/')),
                'andalus.kg',
              ) ==
              null,
      code,
    );
    // База закрывается до удаления папки: иначе Windows держит файл
    db.close();
  } finally {
    dir.deleteSync(recursive: true);
  }

  stdout.writeln(failures == 0 ? '\nВсё хорошо' : '\nОшибок: $failures');
  exit(failures == 0 ? 0 : 1);
}
