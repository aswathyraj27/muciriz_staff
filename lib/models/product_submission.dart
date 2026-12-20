class ProductSubmissionModel {
  final String id;
  final String name;
  final String category;
  final String grossWeight;
  final String netWeight;
  final double price;
  final String gstPercentage;
  final bool enableGst;
  final String status;
  final String image;
  final String addedTime;

  ProductSubmissionModel({
    required this.id,
    required this.name,
    required this.category,
    required this.grossWeight,
    required this.netWeight,
    required this.price,
    required this.gstPercentage,
    required this.enableGst,
    required this.status,
    required this.image,
    required this.addedTime,
  });
}
