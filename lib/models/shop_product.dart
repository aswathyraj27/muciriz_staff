enum StockStatus { inStock, lowStock, outOfStock }

class ShopProductModel {
  final String id;
  final String name;
  final String? brandId;
  final String brandName;
  final String? categoryId;
  final String category;
  final String unit;
  final double price;
  final String image;
  final StockStatus stockStatus;
  final String? lowStockText;
  int cartQty;
  int stockCount;
  final int? grossWeight;
  final int? netWeight;
  final bool? gstApplicable;
  final int? gstPercent;

  ShopProductModel({
    required this.id,
    required this.name,
    this.brandId,
    this.brandName = 'No Brand',
    this.categoryId,
    required this.category,
    required this.unit,
    required this.price,
    required this.image,
    this.stockStatus = StockStatus.inStock,
    this.lowStockText,
    this.cartQty = 0,
    this.stockCount = 0,
    this.grossWeight,
    this.netWeight,
    this.gstApplicable,
    this.gstPercent,
  });
}

