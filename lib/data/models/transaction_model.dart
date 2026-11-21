import 'package:hive/hive.dart';
import 'cart_item_model.dart';

part 'transaction_model.g.dart';

@HiveType(typeId: 2)
class TransactionModel extends HiveObject {
  @HiveField(0)
  final String transactionId;

  @HiveField(1)
  final DateTime timestamp;

  @HiveField(2)
  final List<CartItemModel> items;

  @HiveField(3)
  final double totalAmount;

  @HiveField(4)
  final String paymentMethod;

  @HiveField(5)
  bool isSynced;

  TransactionModel({
    required this.transactionId,
    required this.timestamp,
    required this.items,
    required this.totalAmount,
    required this.paymentMethod,
    this.isSynced = false,
  });
}
