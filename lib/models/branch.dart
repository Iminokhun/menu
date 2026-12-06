import '../l10n/languages.dart';
import 'json_read.dart';

/// Филиал — отдельное заведение со своим меню.
///
/// Заменяет таблицу `shop`, в которой была ровно одна строка: приложение
/// читало её через `.single()`, и со вторым филиалом это падало бы.
class Branch {
  final String id;

  /// Короткое имя для ссылки QR-кода: `?branch=center`.
  final String slug;

  final String name;
  final String slogan;
  final String phone;
  final String logoUrl;

  /// Где филиал: улица и дом, ссылка на 2GIS / Google Maps, часы работы.
  /// Гость видит их в каталоге кафе на главной сайта.
  final String address;
  final String mapUrl;
  final String hours;

  /// Ссылка, из которой рисуется QR-код. У каждого филиала своя,
  /// со своим `?branch=`, иначе оба кода ведут в одно меню.
  final String qrUrl;

  final int sortOrder;

  /// Оформление меню, которое задало кафе в админке
  final BranchStyle style;

  /// Языки меню, первый — основной: на нём названия блюд в `name`.
  final List<String> languages;

  String get mainLanguage => languages.first;

  /// Номер WhatsApp, куда уходят заказы с сайта: только цифры с кодом
  /// страны, `996555112233`. Пусто — филиал заказы не принимает.
  final String orderWhatsapp;

  /// Стоимость доставки. 0 — бесплатно.
  final double deliveryPrice;

  /// Минимальная сумма заказа с доставкой. 0 — порога нет.
  final double minOrder;

  /// Принимает ли филиал самовывоз. Выключают те, кто только возит.
  final bool pickupEnabled;

  /// Выдано ли филиалу право принимать отзывы. Решает владелец платформы.
  /// Отзыв никуда не пересылается — он сохраняется и виден кафе в админке.
  final bool reviewsEnabled;

  /// Можно ли заказать в этом филиале. Номер проверяется ещё раз здесь:
  /// в сохранённой копии меню от старой версии его может не быть вовсе
  /// или он может быть испорчен — тогда ссылка вела бы в никуда.
  bool get canOrderByWhatsapp =>
      RegExp(r'^\d{10,15}$').hasMatch(orderWhatsapp);

  /// Сколько не хватает до минимального заказа с доставкой; 0 — хватает.
  ///
  /// Считается по сумме блюд, без стоимости доставки: иначе гость добирал
  /// бы порог ценой самой доставки, то есть ничего бы не добирал.
  ///
  /// Живёт здесь, а не на экранах: порог показывает и корзина, и
  /// оформление заказа, и расходиться им нельзя.
  double deliveryShortfall(double itemsTotal) {
    final left = minOrder - itemsTotal;
    return left > 0 ? left : 0;
  }

  const Branch({
    required this.id,
    required this.slug,
    required this.name,
    this.slogan = '',
    this.phone = '',
    this.logoUrl = '',
    this.address = '',
    this.mapUrl = '',
    this.hours = '',
    this.qrUrl = '',
    this.sortOrder = 0,
    this.style = const BranchStyle(),
    this.languages = const ['ru'],
    this.orderWhatsapp = '',
    this.deliveryPrice = 0,
    this.minOrder = 0,
    this.pickupEnabled = true,
    this.reviewsEnabled = false,
  });

  /// Подстановки на случай пустых полей живут здесь, а не на экране:
  /// филиал читают и экран гостя, и админка.
  factory Branch.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String?) ?? '';
    final slogan = (json['slogan'] as String?) ?? '';
    return Branch(
      id: json['id'] as String,
      slug: (json['slug'] as String?) ?? '',
      name: name.isEmpty ? 'MENU' : name,
      slogan: slogan.isEmpty ? 'Добро пожаловать' : slogan,
      phone: (json['phone'] as String?) ?? '',
      logoUrl: (json['logo_url'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      mapUrl: (json['map_url'] as String?) ?? '',
      hours: (json['hours'] as String?) ?? '',
      qrUrl: (json['qr_url'] as String?) ?? '',
      sortOrder: jsonInt(json['sort_order']),
      style: BranchStyle.fromJson(json),
      languages: _languages(json['languages']),
      orderWhatsapp: (json['order_whatsapp'] as String?) ?? '',
      deliveryPrice: jsonDouble(json['delivery_price']),
      // Старая копия меню порога не знает: заказ пройдёт как раньше
      minOrder: jsonDouble(json['min_order']),
      // И про самовывоз не знает: `!= false`, а не `== true`, — пропавшее
      // поле не должно отнимать у гостя способ получения
      pickupEnabled: json['pickup_enabled'] != false,
      // Старая копия меню этого ключа не знает: кнопка отзыва просто не
      // появится, пока меню не обновится
      reviewsEnabled: json['reviews_enabled'] == true,
    );
  }

  /// Языки, которые это приложение знает. Пустой список (старый сервер,
  /// старая копия меню) — русский: на нём меню было всегда.
  static List<String> _languages(Object? v) {
    final known = jsonStrings(v).where((c) => menuLanguage(c) != null).toList();
    return known.isEmpty ? const ['ru'] : known;
  }
}

/// Оформление меню филиала. Пустая строка в любом поле — «как по умолчанию».
/// Варианты совпадают со списком на сервере (server/lib/api.dart, _styleChoices).
class BranchStyle {
  /// Тема: midnight, porcelain, royal, sea, sakura, highContrast
  final String theme;

  /// Фирменный цвет `#RRGGBB` вместо цвета темы
  final String accent;

  /// Своя картинка фона
  final String bgUrl;

  /// small, normal, large
  final String cardSize;

  /// sharp, soft, round
  final String corners;

  /// classic, montserrat, playfair, oswald, lora
  final String titleFont;

  const BranchStyle({
    this.theme = '',
    this.accent = '',
    this.bgUrl = '',
    this.cardSize = '',
    this.corners = '',
    this.titleFont = '',
  });

  factory BranchStyle.fromJson(Map<String, dynamic> j) => BranchStyle(
        theme: jsonStr(j['theme']),
        accent: jsonStr(j['accent']),
        bgUrl: jsonStr(j['bg_url']),
        cardSize: jsonStr(j['card_size']),
        corners: jsonStr(j['corners']),
        titleFont: jsonStr(j['title_font']),
      );

  Map<String, String> toJson() => {
        'theme': theme,
        'accent': accent,
        'bg_url': bgUrl,
        'card_size': cardSize,
        'corners': corners,
        'title_font': titleFont,
      };

  BranchStyle copyWith({
    String? theme,
    String? accent,
    String? bgUrl,
    String? cardSize,
    String? corners,
    String? titleFont,
  }) =>
      BranchStyle(
        theme: theme ?? this.theme,
        accent: accent ?? this.accent,
        bgUrl: bgUrl ?? this.bgUrl,
        cardSize: cardSize ?? this.cardSize,
        corners: corners ?? this.corners,
        titleFont: titleFont ?? this.titleFont,
      );

  @override
  bool operator ==(Object other) =>
      other is BranchStyle &&
      other.theme == theme &&
      other.accent == accent &&
      other.bgUrl == bgUrl &&
      other.cardSize == cardSize &&
      other.corners == corners &&
      other.titleFont == titleFont;

  @override
  int get hashCode => Object.hash(theme, accent, bgUrl, cardSize, corners, titleFont);
}
