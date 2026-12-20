class MiscPurchaseModel {
  final String id;
  final String item;
  final String qty;
  final double cost;
  final String date;
  final String notes;
  final bool receiptAttached;
  final String? receiptImage;

  MiscPurchaseModel({
    required this.id,
    required this.item,
    required this.qty,
    required this.cost,
    required this.date,
    required this.notes,
    required this.receiptAttached,
    this.receiptImage,
  });
}
