enum OrderStatus {
  pending,
  confirmed,
  outForDelivery,
  delivered,
  completed,
  cancelled,
}

extension OrderStatusExtension on OrderStatus {
  String get nameString {
    switch (this) {
      case OrderStatus.pending:
        return 'PENDING';
      case OrderStatus.confirmed:
        return 'CONFIRMED';
      case OrderStatus.outForDelivery:
        return 'OUT FOR DELIVERY';
      case OrderStatus.delivered:
        return 'DELIVERED';
      case OrderStatus.completed:
        return 'COMPLETED';
      case OrderStatus.cancelled:
        return 'CANCELLED';
    }
  }

  String get backendString {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'OrderConfirmed';
      case OrderStatus.outForDelivery:
        return 'OutForDelivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class OrderItem {
  final String id;
  final String name;
  final String sku;
  final double price;
  final int qty;
  final String? unit;
  final double? gstPercent;
  final String image;
  final double unitPrice;
  final int discountPercent;
  final bool isMembershipDiscount;
  final double lineTotalWithGst;

  OrderItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.price,
    required this.qty,
    this.unit,
    this.gstPercent,
    required this.image,
    required this.unitPrice,
    required this.discountPercent,
    required this.isMembershipDiscount,
    required this.lineTotalWithGst,
  });
}

class TimelineItem {
  final String id;
  final String title;
  final String subtitle;
  final String timestamp;
  final bool completed;
  final bool isCurrent;

  TimelineItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.completed,
    this.isCurrent = false,
  });
}

class OrderModel {
  final String id;
  final String orderNumber;
  final String customerName;
  final String phone;
  final String addressLine1;
  final String addressLine2;
  OrderStatus status;
  final bool isPreOrder;
  final String dateSlot;
  final String paymentMethod;
  final double? storeCreditAvailable;
  final List<OrderItem> items;
  final List<TimelineItem> timeline;
  final double subtotal;
  final double gstAmount;
  final double totalAmount;
  final double discountAmount;
  final String? assignedStaffId;
  final bool isExpressDelivery;
  final String? notes;
  final String? provisionReviewStatus;
  final String? staffComment;
  final String? reviewedByName;
  final String? reviewedByRole;
  final DateTime? reviewedAt;
  final String? locationId;
  final String? locationName;

  OrderModel({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.phone,
    required this.addressLine1,
    required this.addressLine2,
    required this.status,
    this.isPreOrder = false,
    required this.dateSlot,
    required this.paymentMethod,
    this.storeCreditAvailable,
    required this.items,
    required this.timeline,
    required this.subtotal,
    required this.gstAmount,
    required this.totalAmount,
    required this.discountAmount,
    this.assignedStaffId,
    this.isExpressDelivery = false,
    this.notes,
    this.provisionReviewStatus,
    this.staffComment,
    this.reviewedByName,
    this.reviewedByRole,
    this.reviewedAt,
    this.locationId,
    this.locationName,
  });
}
