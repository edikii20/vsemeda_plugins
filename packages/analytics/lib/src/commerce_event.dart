/// Электронная коммерция: экраны, товары, корзина, покупка.
///
/// Цены и количество передаются строками, чтобы не терять точность.
sealed class CommerceEvent {
  const CommerceEvent();
}

final class CommerceScreen extends CommerceEvent {
  const CommerceScreen({required this.name, this.payload});

  final String name;
  final Map<String, String>? payload;
}

final class CommerceProductView extends CommerceEvent {
  const CommerceProductView({required this.product, required this.screen});

  final CommerceProduct product;

  /// Экран, на котором открыли товар.
  final CommerceScreen screen;
}

final class CommerceCartAdd extends CommerceEvent {
  const CommerceCartAdd(this.item);

  final CommerceItem item;
}

final class CommerceCartRemove extends CommerceEvent {
  const CommerceCartRemove(this.item);

  final CommerceItem item;
}

final class CommercePurchase extends CommerceEvent {
  const CommercePurchase({required this.orderId, required this.items});

  final String orderId;
  final List<CommerceItem> items;
}

class CommerceProduct {
  const CommerceProduct({
    required this.id,
    required this.name,
    required this.price,
    required this.currency,
    this.payload,
    this.promocodes,
  });

  final String id;
  final String name;
  final String price;
  final String currency;
  final Map<String, String>? payload;
  final List<String>? promocodes;
}

/// Товар в корзине или заказе.
class CommerceItem {
  const CommerceItem({
    required this.product,
    required this.quantity,
    required this.total,
  });

  final CommerceProduct product;
  final String quantity;

  /// Выручка за всё количество.
  final String total;
}
