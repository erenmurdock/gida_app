import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/presentation/widgets/panel/pending_pickups_section.dart';
import 'package:gida_app/features/orders/domain/order.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';

Order _order({required String code, int quantity = 1}) => Order(
  id: 'o-1',
  bagId: 'b-1',
  customerId: 'c-1',
  customerName: 'Mert A.',
  businessId: 'biz-1',
  businessName: 'Moda Fırını',
  category: BagCategory.firin,
  address: '',
  latitude: 0,
  longitude: 0,
  pickupStart: DateTime(2026, 11, 13, 19),
  pickupEnd: DateTime(2026, 11, 13, 20),
  quantity: quantity,
  unitPrice: 60,
  totalPrice: 60.0 * quantity,
  originalTotal: 180.0 * quantity,
  commissionRate: 0,
  status: OrderStatus.odendi,
  pickupCode: code,
  createdAt: DateTime(2026, 11, 13, 9),
);

Future<void> _pump(WidgetTester tester, Order order) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: PendingPickupsSection(orders: [order])),
  ),
);

void main() {
  testWidgets('kod varsa son 3 hane gösterilir', (tester) async {
    await _pump(tester, _order(code: '418207'));
    expect(find.text('1 paket · kod sonu 207'), findsOneWidget);
  });

  testWidgets('kod yoksa (Supabase) "kod sonu" hiç gösterilmez', (
    tester,
  ) async {
    await _pump(tester, _order(code: '', quantity: 2));
    expect(find.text('2 paket'), findsOneWidget);
    expect(find.textContaining('kod sonu'), findsNothing);
  });
}
