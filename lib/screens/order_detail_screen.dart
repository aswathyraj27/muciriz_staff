import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';

class OrderDetailScreen extends StatefulWidget {
  final OrderModel order;
  final VoidCallback onBack;
  final Function(
    OrderModel order,
    OrderStatus newStatus, {
    String? paymentMethod,
    String? comment,
    String? provisionStatus,
  }) onUpdateOrderStatus;

  const OrderDetailScreen({
    Key? key,
    required this.order,
    required this.onBack,
    required this.onUpdateOrderStatus,
  }) : super(key: key);

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderModel _order;
  late OrderStatus _currentStatus;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _downloadBill() async {
    final urlString = ApiService().getInvoiceUrl(_order.id);
    final uri = Uri.parse(urlString);
    try {
      bool launched = false;
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.picture_as_pdf, color: Colors.white),
              SizedBox(width: 8),
              Text('Opening invoice PDF...'),
            ],
          ),
          backgroundColor: Color(0xFF00626A),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final errStr = e.toString();
      final isChannelError = errStr.contains('channel-error') || errStr.contains('Unable to establish connection');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isChannelError
                ? 'Please restart/rebuild the app to enable native PDF download plugin.'
                : 'Could not open invoice: $e',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    NotificationService().stopAlarm();
    _order = widget.order;
    _currentStatus = widget.order.status;
    _fetchOrderDetails();
  }

  Future<void> _fetchOrderDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final fetchedOrder = await ApiService().getOrderById(_order.id);
      setState(() {
        _order = fetchedOrder;
        _currentStatus = fetchedOrder.status;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _handleStatusChange(
    OrderStatus newStatus, {
    String? paymentMethod,
    String? comment,
    String? provisionStatus,
  }) async {
    NotificationService().stopAlarm();
    setState(() {
      _isLoading = true;
    });
    try {
      await widget.onUpdateOrderStatus(
        _order,
        newStatus,
        paymentMethod: paymentMethod,
        comment: comment,
        provisionStatus: provisionStatus,
      );
      await _fetchOrderDetails();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order status updated to ${newStatus.nameString}'),
          backgroundColor: const Color(0xFF00626A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showCommentActionDialog({
    required String title,
    required String subtitle,
    required String confirmLabel,
    required Color confirmColor,
    bool requireComment = false,
    String hintText = 'Add comment for customer (optional)...',
    required Future<void> Function(String comment) onSubmit,
  }) async {
    final commentController = TextEditingController();
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0B1C30),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF3E494A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: commentController,
                    maxLines: 3,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      if (errorMsg != null) {
                        setDialogState(() => errorMsg = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: const TextStyle(fontSize: 13),
                      errorText: errorMsg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final text = commentController.text.trim();
                    if (requireComment && text.length < 2) {
                      setDialogState(
                        () => errorMsg = 'Please enter a reason/comment.',
                      );
                      return;
                    }
                    Navigator.of(dialogCtx).pop();
                    await onSubmit(text);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: confirmColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(confirmLabel),
                ),
              ],
            );
          },
        );
      },
    );

    commentController.dispose();
  }

  Future<void> _submitProvisionReview(String status) async {
    final isAccept = status == 'Accepted';
    await _showCommentActionDialog(
      title: isAccept ? 'Accept Provision List' : 'Reject Provision List',
      subtitle: isAccept
          ? 'Optionally add a comment for the customer (e.g. item weights or availability).'
          : 'Mention why the provision list was rejected so the customer sees it in their app.',
      confirmLabel: isAccept ? 'Accept' : 'Reject',
      confirmColor: isAccept ? const Color(0xFF00626A) : Colors.red.shade700,
      requireComment: !isAccept,
      hintText: isAccept
          ? 'Add comment for customer (optional)...'
          : 'Reason / comment for rejection...',
      onSubmit: (comment) async {
        setState(() => _isLoading = true);
        try {
          await ApiService().reviewProvisionList(
            _order.id,
            status: status,
            comment: comment.isNotEmpty ? comment : null,
          );
          await _fetchOrderDetails();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Provision list marked $status'),
              backgroundColor:
                  isAccept ? const Color(0xFF00626A) : Colors.red.shade700,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to submit review: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }

  void _showPaymentCollectionDialog() {
    String selectedPayment = 'Cash';
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Confirm Payment Collection',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0B1C30),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF3E494A), size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF3E494A),
                        height: 1.4,
                      ),
                      children: [
                        const TextSpan(text: 'Please select the payment method collected for this order (Grand Total: '),
                        TextSpan(
                          text: '₹${_order.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                        ),
                        const TextSpan(text: ').'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Collected Payment Mode',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF0E7C86), width: 1.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedPayment,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF3E494A)),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setStateDialog(() {
                              selectedPayment = val;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _handleStatusChange(OrderStatus.delivered, paymentMethod: selectedPayment);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00626A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: const Text(
                      'Confirm & Complete Order',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0B1C30),
                      side: const BorderSide(color: Color(0xFFBDC9CA)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: Text('Order ${order.orderNumber}'),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchOrderDetails,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626A)),
                ),
              )
            : _errorMessage != null
                ? Center(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 48, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(
                            'Failed to load order details:\n$_errorMessage',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 16, color: Color(0xFF3E494A)),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: _fetchOrderDetails,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try Again'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00626A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: Color(0xFFBDC9CA)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'Current Status',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF3E494A),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDDFBFF),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        _currentStatus.nameString,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF00626A),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.isPreOrder || order.isExpressDelivery) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (order.isPreOrder) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade100,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'PRE-ORDER',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.amber.shade900,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (order.isPreOrder && order.isExpressDelivery)
                                        const SizedBox(width: 8),
                                      if (order.isExpressDelivery) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade100,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'EXPRESS DELIVERY',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.red.shade900,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                                if (_currentStatus == OrderStatus.pending ||
                                    _currentStatus == OrderStatus.confirmed ||
                                    _currentStatus == OrderStatus.outForDelivery ||
                                    _currentStatus == OrderStatus.delivered) ...[
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      if (_currentStatus == OrderStatus.pending) ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _showCommentActionDialog(
                                              title: 'Accept Order',
                                              subtitle:
                                                  'Confirm this order and optionally send a comment to the customer.',
                                              confirmLabel: 'Accept',
                                              confirmColor: const Color(0xFF0E7C86),
                                              onSubmit: (comment) async {
                                                _handleStatusChange(
                                                  OrderStatus.confirmed,
                                                  comment: comment,
                                                  provisionStatus:
                                                      (order.notes != null && order.notes!.isNotEmpty)
                                                          ? 'Accepted'
                                                          : null,
                                                );
                                              },
                                            ),
                                            icon: const Icon(Icons.check, size: 18),
                                            label: const Text('Accept'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF0E7C86),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _showCommentActionDialog(
                                              title: 'Reject Order',
                                              subtitle:
                                                  'Provide a reason or comment. This will be shown to the customer.',
                                              confirmLabel: 'Reject',
                                              confirmColor: Colors.red.shade700,
                                              requireComment: true,
                                              hintText: 'Reason / comment for rejection...',
                                              onSubmit: (comment) async {
                                                _handleStatusChange(
                                                  OrderStatus.cancelled,
                                                  comment: comment,
                                                  provisionStatus: 'Rejected',
                                                );
                                              },
                                            ),
                                            icon: const Icon(Icons.close, size: 18),
                                            label: const Text('Reject'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.red.shade700,
                                              side: BorderSide(color: Colors.red.shade400),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (_currentStatus == OrderStatus.confirmed) ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _handleStatusChange(OrderStatus.outForDelivery),
                                            icon: const Icon(Icons.local_shipping, size: 18),
                                            label: const Text('Mark Out for Delivery'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF0E7C86),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (_currentStatus == OrderStatus.outForDelivery) ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: _showPaymentCollectionDialog,
                                            icon: const Icon(Icons.delivery_dining, size: 18),
                                            label: const Text('Mark Delivered'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF0E7C86),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (_currentStatus == OrderStatus.delivered) ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _handleStatusChange(OrderStatus.completed),
                                            icon: const Icon(Icons.verified, size: 18),
                                            label: const Text('Mark Completed'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green.shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'CUSTOMER DETAILS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                            color: Color(0xFF3E494A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Column(
                          children: [
                            _buildInfoTile(Icons.person, 'Customer', order.customerName),
                            const SizedBox(height: 8),
                            _buildInfoTile(
                              Icons.phone,
                              'Phone (Tap to open WhatsApp)',
                              order.phone,
                              trailingIcon: Icons.chat_outlined,
                              onTap: () async {
                                final digits = order.phone.replaceAll(RegExp(r'[^\d]'), '');
                                if (digits.isEmpty) return;
                                final waNumber = digits.length == 10 ? '91$digits' : digits;
                                final uri = Uri.parse('https://wa.me/$waNumber');
                                try {
                                  bool launched = false;
                                  if (await canLaunchUrl(uri)) {
                                    launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  }
                                  if (!launched) {
                                    launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
                                  }
                                  if (!launched && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Could not open WhatsApp.')),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Could not open WhatsApp: $e')),
                                    );
                                  }
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            _buildInfoTile(
                              Icons.location_on,
                              'Address',
                              '${order.addressLine1}${order.addressLine2.isNotEmpty ? ", ${order.addressLine2}" : ""}',
                            ),
                            const SizedBox(height: 8),
                            _buildInfoTile(Icons.payment, 'Payment Method', order.paymentMethod),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'ORDER ITEMS & BILL SUMMARY',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                                color: Color(0xFF3E494A),
                              ),
                            ),
                            if (_order.status != OrderStatus.cancelled)
                              InkWell(
                                onTap: _downloadBill,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
                                  child: Row(
                                    children: const [
                                      Icon(
                                        Icons.download,
                                        size: 16,
                                        color: Color(0xFF00626A),
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Download Bill',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF00626A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Table Header
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF00626a),
                                    borderRadius: BorderRadius.only(
                                      topLeft: Radius.circular(8),
                                      topRight: Radius.circular(8),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 40,
                                        child: Text(
                                          'Product (Item)',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 22,
                                        child: Text(
                                          'Unit Price',
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 10,
                                        child: Text(
                                          'Qty',
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 23,
                                        child: Text(
                                          'Selling Price',
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Table Rows
                                ...order.items.map((item) {
                                  final int qty = item.qty;
                                  final double sellingPrice = item.lineTotalWithGst;
                                  final double unitPrice = qty > 0 ? (sellingPrice / qty) : sellingPrice;

                                  final int discountPercent = item.discountPercent;
                                  final bool isMembership = item.isMembershipDiscount;

                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(color: Color(0xFFEEEEEE)),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          flex: 45,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF1a1c1c),
                                                ),
                                              ),
                                              if (discountPercent > 0) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  isMembership
                                                      ? '[Membership Disc: $discountPercent%]'
                                                      : '[Promo Offer: $discountPercent% OFF]',
                                                  style: const TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF16A34A),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 22,
                                          child: Text(
                                            '₹${unitPrice.toStringAsFixed(2)}',
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1a1c1c),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 10,
                                          child: Text(
                                            '$qty',
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1a1c1c),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 23,
                                          child: Text(
                                            '₹${sellingPrice.toStringAsFixed(2)}',
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1a1c1c),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                                const SizedBox(height: 16),
                                Builder(
                                  builder: (context) {
                                    final double inclusiveSubtotal = order.subtotal + order.gstAmount;
                                    final double deliveryFee = (order.totalAmount - inclusiveSubtotal).clamp(0.0, double.infinity);

                                    return Column(
                                      children: [
                                        _buildSummaryRow('Subtotal', '₹${inclusiveSubtotal.toStringAsFixed(2)}'),
                                        if (deliveryFee > 0.01) ...[
                                          const SizedBox(height: 4),
                                          _buildSummaryRow('Delivery Fee', '₹${deliveryFee.toStringAsFixed(2)}'),
                                        ],
                                        const Divider(height: 16, color: Color(0xFFEEEEEE)),
                                        _buildSummaryRow(
                                          'Grand Total',
                                          '₹${order.totalAmount.toStringAsFixed(2)}',
                                          isBold: true,
                                        ),
                                        if (order.discountAmount > 0.01) ...[
                                          const SizedBox(height: 4),
                                          _buildSummaryRow('Total Savings', '₹${order.discountAmount.toStringAsFixed(2)}', isDiscount: true),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (order.notes != null && order.notes!.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'PROVISION LIST',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              color: Color(0xFF3E494A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2F1),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF80CBC4)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Row(
                                          children: [
                                            Icon(Icons.assignment_outlined, size: 18, color: Color(0xFF00626A)),
                                            SizedBox(width: 8),
                                            Text(
                                              'Provision List Requested',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF004D40),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: order.provisionReviewStatus == 'Accepted'
                                                ? Colors.green.shade100
                                                : (order.provisionReviewStatus == 'Rejected'
                                                    ? Colors.red.shade100
                                                    : Colors.amber.shade100),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            (order.provisionReviewStatus ?? 'Pending').toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: order.provisionReviewStatus == 'Accepted'
                                                  ? Colors.green.shade900
                                                  : (order.provisionReviewStatus == 'Rejected'
                                                      ? Colors.red.shade900
                                                      : Colors.amber.shade900),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      order.notes!,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF004D40),
                                        height: 1.4,
                                      ),
                                    ),
                                    if (order.staffComment != null && order.staffComment!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFB2DFDB)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${order.reviewedByRole == 'admin' ? 'Admin' : 'Staff'}${order.reviewedByName != null ? ' (${order.reviewedByName})' : ''} Comment:',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF3E494A),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              order.staffComment!,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF0B1C30),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _submitProvisionReview('Accepted'),
                                            icon: const Icon(Icons.check_circle_outline, size: 16),
                                            label: const Text('Accept'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF00626A),
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _submitProvisionReview('Rejected'),
                                            icon: const Icon(Icons.cancel_outlined, size: 16),
                                            label: const Text('Reject'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.red.shade700,
                                              side: BorderSide(color: Colors.red.shade400),
                                              backgroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (order.timeline.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'ORDER HISTORY',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              color: Color(0xFF3E494A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: order.timeline.map((event) {
                                  final isLast = order.timeline.last == event;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12.0),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Column(
                                          children: [
                                            Container(
                                              width: 12,
                                              height: 12,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF00626A),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            if (!isLast)
                                              Container(
                                                width: 2,
                                                height: 40,
                                                color: const Color(0xFFBDC9CA),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                event.title,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                  color: Color(0xFF0B1C30),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                event.subtitle,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF3E494A),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          event.timestamp,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF3E494A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildInfoTile(
    IconData icon,
    String label,
    String value, {
    IconData? trailingIcon,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF00626A).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF00626A)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF3E494A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: onTap != null ? const Color(0xFF00626A) : const Color(0xFF0B1C30),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailingIcon != null)
                Icon(trailingIcon, size: 18, color: const Color(0xFF16A34A)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false, bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isDiscount ? const Color(0xFF5E5E5E) : const Color(0xFF3E494A),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isDiscount ? const Color(0xFF5E5E5E) : (isBold ? const Color(0xFF00626A) : const Color(0xFF1a1c1c)),
          ),
        ),
      ],
    );
  }
}
