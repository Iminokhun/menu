import 'package:flutter/foundation.dart';

import 'order_message.dart';

/// Что гость уже вписал в оформление заказа.
///
/// Гость заполнял имя, телефон и адрес, вспоминал про ещё одно блюдо,
/// выходил в меню — и возвращался в пустую форму: шторка оформления
/// закрывается вместе со своим состоянием, а контролеры полей умирают
/// вместе с ней. Теперь введённое дожидается его здесь.
///
/// **Только в памяти, не на диске.** В зале кафе бывает общий планшет, а
/// заказывают и с чужого телефона: имя, номер и адрес не должны
/// достаться следующему гостю. По той же причине живёт ровно столько же,
/// сколько корзина, — одно правило без исключений: корзину очистили,
/// заказ отправили или ушли в другое кафе, значит и контакты забыты.
@immutable
class GuestDetails {
  final String name;
  final String phone;
  final String address;
  final String comment;

  /// Доставка или самовывоз: выбор тоже сбрасывался на доставку
  final OrderType type;

  const GuestDetails({
    this.name = '',
    this.phone = '',
    this.address = '',
    this.comment = '',
    this.type = OrderType.delivery,
  });

  static const empty = GuestDetails();
}

/// Не `ValueNotifier`: на это никто не подписан, форма читает значение
/// один раз при открытии. Уведомления создавали бы впечатление, что
/// где-то что-то перерисовывается само.
GuestDetails guestDetails = GuestDetails.empty;

/// Забыть введённое. Зовётся отовсюду, где пустеет корзина.
void forgetGuestDetails() => guestDetails = GuestDetails.empty;
