import 'package:cafe_andalus_menu/l10n/app_localizations.dart';
import 'package:cafe_andalus_menu/models/branch.dart';
import 'package:cafe_andalus_menu/models/product.dart';
import 'package:cafe_andalus_menu/order/guest_details.dart';
import 'package:cafe_andalus_menu/order/order_delivery.dart';
import 'package:cafe_andalus_menu/order/order_message.dart';
import 'package:cafe_andalus_menu/screens/checkout_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Подставная отправка: ничего не открывает и никуда не ходит, только
/// запоминает, с чем её позвали.
class _FakeDelivery extends OrderDelivery {
  final OrderReceipt? receipt;
  int calls = 0;
  OrderDraft? last;

  _FakeDelivery({this.receipt});

  @override
  bool get canOrder => true;

  @override
  bool get opensWhatsapp => true;

  @override
  Future<OrderReceipt?> submit(
    OrderDraft draft, {
    required Branch branch,
    required String lang,
  }) async {
    calls++;
    last = draft;
    return receipt;
  }
}

const _branch = Branch(
  id: 'b1',
  slug: 'center',
  name: 'Андалус, Центр',
  address: 'ул. Киевская 95, 2 этаж',
  orderWhatsapp: '996555112233',
  deliveryPrice: 150,
);

/// Тот же филиал, но с порогом доставки выше корзины: 2×280 = 560 при
/// пороге 900, не хватает 340
const _minOrderBranch = Branch(
  id: 'b1',
  slug: 'center',
  name: 'Андалус, Центр',
  address: 'ул. Киевская 95, 2 этаж',
  orderWhatsapp: '996555112233',
  deliveryPrice: 150,
  minOrder: 900,
);

Future<void> _open(
  WidgetTester tester,
  OrderDelivery delivery, {
  Branch branch = _branch,
}) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  globalCart.value = [
    CartItem(
      product: Product(id: 'p1', parentId: '', name: 'Лагман', price: 280),
      quantity: 2,
    ),
  ];
  addTearDown(() => globalCart.value = []);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: Scaffold(
        body: CheckoutSheet(branch: branch, delivery: delivery),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  tester.takeException();
}

Future<void> _tapSend(WidgetTester tester) async {
  await tester.tap(find.text('ОТПРАВИТЬ В WHATSAPP'));
  await tester.pump(const Duration(seconds: 1));
  tester.takeException();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  // Введённое переживает закрытие шторки — в том числе из прошлого теста
  setUp(forgetGuestDetails);

  group('кому доступен заказ', () {
    // Тесты идут не в браузере, значит kIsWeb == false — это ровно случай
    // планшета в зале: ссылку там открыть нечем (open_link_io.dart —
    // заглушка), поэтому и кнопки быть не должно
    test('вне браузера заказ недоступен, даже если номер задан', () {
      expect(OrderDelivery.forBranch(_branch).canOrder, isFalse);
    });

    test('без филиала — тоже недоступен', () {
      expect(OrderDelivery.forBranch(null).canOrder, isFalse);
    });

    test('филиал без номера: заказ недоступен', () {
      const noNumber = Branch(id: 'b', slug: 'b', name: 'Без номера');
      expect(OrderDelivery.forBranch(noNumber).canOrder, isFalse);
    });
  });

  testWidgets('пустые поля: ошибки у полей, заказ не уходит', (tester) async {
    final delivery = _FakeDelivery();
    await _open(tester, delivery);

    await _tapSend(tester);

    expect(find.text('Укажите имя'), findsOneWidget);
    expect(find.text('Укажите телефон'), findsOneWidget);
    expect(find.text('Укажите адрес доставки'), findsOneWidget);
    expect(delivery.calls, 0);
  });

  testWidgets('заполненная доставка уходит один раз и с адресом', (
    tester,
  ) async {
    final delivery = _FakeDelivery();
    await _open(tester, delivery);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
    await _tapSend(tester);

    expect(delivery.calls, 1);
    expect(delivery.last!.type, OrderType.delivery);
    expect(delivery.last!.address, 'Киевская 95');
    expect(delivery.last!.phone, '0555112233');
    expect(delivery.last!.deliveryTotal, 150);
    // Корзина очищена: иначе гость отправит второй такой же заказ
    expect(globalCart.value, isEmpty);
    expect(find.text('Открыть WhatsApp ещё раз'), findsNothing);
  });

  testWidgets('самовывоз: адреса не спрашивают, доставку не считают', (
    tester,
  ) async {
    final delivery = _FakeDelivery();
    await _open(tester, delivery);

    await tester.tap(find.text('Самовывоз'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Адрес доставки'), findsNothing);
    expect(find.textContaining('Андалус, Центр'), findsWidgets);
    expect(find.text('Доставка:'), findsNothing);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await _tapSend(tester);

    expect(delivery.calls, 1);
    expect(delivery.last!.type, OrderType.pickup);
    expect(delivery.last!.address, '');
    expect(delivery.last!.deliveryTotal, 0);
  });

  testWidgets('исчезнувшие блюда: гостю об этом говорят', (tester) async {
    final delivery = _FakeDelivery(
      receipt: const OrderReceipt(
        id: 'o1',
        code: 'A7F3',
        itemsTotal: 0,
        deliveryTotal: 150,
        total: 150,
        missing: 1,
      ),
    );
    await _open(tester, delivery);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
    await _tapSend(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('перезвонит'), findsOneWidget);
  });

  // Цена блюда могла измениться, пока гость заполнял форму, — или меню на
  // устройстве вообще было из кэша. Тогда в его сообщении одна сумма,
  // а в кафе другая, и молчать об этом нельзя
  testWidgets('сумма в кафе разошлась с показанной — гостю говорят', (
    tester,
  ) async {
    final delivery = _FakeDelivery(
      receipt: const OrderReceipt(
        id: 'o1',
        code: 'A7F3K2',
        itemsTotal: 700, // на экране было 560: 2 x 280
        deliveryTotal: 150,
        total: 850,
        missing: 0,
      ),
    );
    await _open(tester, delivery);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
    await _tapSend(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('850'), findsOneWidget);
  });

  testWidgets('суммы сошлись — лишнего не говорим', (tester) async {
    final delivery = _FakeDelivery(
      receipt: const OrderReceipt(
        id: 'o1',
        code: 'A7F3K2',
        itemsTotal: 560,
        deliveryTotal: 150,
        total: 710,
        missing: 0,
      ),
    );
    await _open(tester, delivery);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
    await _tapSend(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('Цены изменились'), findsNothing);
    expect(find.textContaining('не сохранился'), findsNothing);
  });

  testWidgets('заказ не сохранился — гостя не пугаем, но говорим', (
    tester,
  ) async {
    final delivery = _FakeDelivery(); // receipt == null
    await _open(tester, delivery);

    await tester.enterText(find.byType(TextField).at(0), 'Азамат');
    await tester.enterText(find.byType(TextField).at(1), '0555112233');
    await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
    await _tapSend(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('WhatsApp'), findsWidgets);
    expect(find.textContaining('не сохранился'), findsOneWidget);
  });

  group('минимальная сумма заказа', () {
    testWidgets('доставка ниже порога не отправляется', (tester) async {
      final delivery = _FakeDelivery();
      await _open(tester, delivery, branch: _minOrderBranch);

      // Гость должен узнать и порог, и сколько ему добрать
      expect(find.text('Минимальный заказ на доставку 900 с.'), findsOneWidget);
      expect(
        find.text('Добавьте ещё на 340 с. или выберите самовывоз'),
        findsOneWidget,
      );

      // Форма заполнена: дело не в имени и телефоне, а именно в пороге
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
      await _tapSend(tester);
      expect(delivery.calls, 0);
    });

    testWidgets('самовывоз порогом не ограничен', (tester) async {
      final delivery = _FakeDelivery();
      await _open(tester, delivery, branch: _minOrderBranch);
      await tester.tap(find.text('Самовывоз'));
      await tester.pump();

      expect(find.textContaining('Минимальный заказ'), findsNothing);
      // При самовывозе адреса нет: имя и телефон
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await _tapSend(tester);
      expect(delivery.calls, 1);
    });

    testWidgets('заказ дотянул до порога — отправляется', (tester) async {
      final delivery = _FakeDelivery();
      // В корзине 2×280 = 560 при пороге 500
      await _open(
        tester,
        delivery,
        branch: const Branch(
          id: 'b1',
          slug: 'center',
          name: 'Андалус, Центр',
          orderWhatsapp: '996555112233',
          minOrder: 500,
        ),
      );

      expect(find.textContaining('Минимальный заказ'), findsNothing);
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
      await _tapSend(tester);
      expect(delivery.calls, 1);
    });
  });

  group('введённое не пропадает', () {
    /// Закрыть шторку: состояние умирает, как при возврате в меню
    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }

    testWidgets('гость ушёл за блюдом и вернулся в заполненную форму', (
      tester,
    ) async {
      await _open(tester, _FakeDelivery());
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
      await tester.enterText(find.byType(TextField).at(3), 'Домофон 12');
      await close(tester);

      await _open(tester, _FakeDelivery());
      expect(find.text('Азамат'), findsOneWidget);
      expect(find.text('0555112233'), findsOneWidget);
      expect(find.text('Киевская 95'), findsOneWidget);
      expect(find.text('Домофон 12'), findsOneWidget);
    });

    testWidgets('выбранный самовывоз тоже запоминается', (tester) async {
      await _open(tester, _FakeDelivery());
      await tester.tap(find.text('Самовывоз'));
      await tester.pump();
      await close(tester);

      await _open(tester, _FakeDelivery());
      // Адреса у самовывоза нет — по нему и видно, что выбор не сбросился
      expect(find.text('Забрать в кафе: Андалус, Центр, ул. Киевская 95, 2 этаж'),
          findsOneWidget);
    });

    testWidgets('самовывоз выключили, пока гость ходил, — снова доставка', (
      tester,
    ) async {
      await _open(tester, _FakeDelivery());
      await tester.tap(find.text('Самовывоз'));
      await tester.pump();
      await close(tester);

      await _open(
        tester,
        _FakeDelivery(),
        branch: const Branch(
          id: 'b1',
          slug: 'center',
          name: 'Андалус, Центр',
          orderWhatsapp: '996555112233',
          pickupEnabled: false,
        ),
      );
      expect(find.text('Только доставка'), findsOneWidget);
      expect(find.text('Адрес доставки'), findsOneWidget);
    });

    testWidgets('заказ отправлен — контакты забыты вместе с корзиной', (
      tester,
    ) async {
      // Весь путь целиком: заполнил, сходил за блюдом, вернулся, отправил.
      // Без первого захода забывать было бы нечего, и проверка прошла бы
      // даже со сломанным кодом
      await _open(tester, _FakeDelivery());
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
      await close(tester);

      final delivery = _FakeDelivery();
      await _open(tester, delivery);
      expect(find.text('Азамат'), findsOneWidget);
      await _tapSend(tester);
      expect(delivery.calls, 1);
      await close(tester);

      await _open(tester, _FakeDelivery());
      expect(find.text('Азамат'), findsNothing);
      expect(find.text('0555112233'), findsNothing);
    });
  });

  group('самовывоз выключён', () {
    const onlyDelivery = Branch(
      id: 'b1',
      slug: 'center',
      name: 'Андалус, Центр',
      orderWhatsapp: '996555112233',
      deliveryPrice: 150,
      pickupEnabled: false,
    );

    testWidgets('выбора нет: вместо кнопок — «Только доставка»', (
      tester,
    ) async {
      final delivery = _FakeDelivery();
      await _open(tester, delivery, branch: onlyDelivery);

      expect(find.text('Самовывоз'), findsNothing);
      expect(find.text('Доставка'), findsNothing);
      expect(find.text('Только доставка'), findsOneWidget);

      // Заказ при этом оформляется как обычно
      await tester.enterText(find.byType(TextField).at(0), 'Азамат');
      await tester.enterText(find.byType(TextField).at(1), '0555112233');
      await tester.enterText(find.byType(TextField).at(2), 'Киевская 95');
      await _tapSend(tester);
      expect(delivery.calls, 1);
      expect(delivery.last?.type, OrderType.delivery);
    });

    testWidgets('в самовывоз не зовут, когда его нет', (tester) async {
      await _open(
        tester,
        _FakeDelivery(),
        branch: const Branch(
          id: 'b1',
          slug: 'center',
          name: 'Андалус, Центр',
          orderWhatsapp: '996555112233',
          minOrder: 900,
          pickupEnabled: false,
        ),
      );

      expect(find.text('Минимальный заказ на доставку 900 с.'), findsOneWidget);
      expect(find.text('Добавьте ещё на 340 с.'), findsOneWidget);
      expect(find.textContaining('выберите самовывоз'), findsNothing);
    });
  });
}
