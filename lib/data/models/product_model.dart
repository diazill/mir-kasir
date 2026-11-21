import 'package:hive/hive.dart';

part 'product_model.g.dart'; // Akan digenerate oleh build_runner

@HiveType(typeId: 0)
class ProductModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String sku;

  @HiveField(2)
  final String name;

  @HiveField(3)
  final double price;

  @HiveField(4)
  final double costPrice;

  @HiveField(5)
  final int stock;

  ProductModel({
    required this.id,
    required this.sku,
    required this.name,
    required this.price,
    required this.costPrice,
    required this.stock,
  });
}
