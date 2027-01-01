import 'package:flutter/material.dart';
import '../models/order.dart';
import '../services/notification_service.dart';

class OrdersListScreen extends StatefulWidget {
  final List<OrderModel> orders;
  final List<Map<String, dynamic>> locations;
  final String? activeLocationId;
  final String? currentStaffId;
  final Future<void> Function(String locationId) onChangeLocation;
  final Function(OrderModel order) onSelectOrder;
  final VoidCallback onStartShopSale;
  final Future<void> Function() onRefresh;
  final VoidCallback? onBack;

  const OrdersListScreen({
    Key? key,
    required this.orders,
    required this.locations,
    this.activeLocationId,
    this.currentStaffId,
    required this.onChangeLocation,
    required this.onSelectOrder,
    required this.onStartShopSale,
    required this.onRefresh,
    this.onBack,
  }) : super(key: key);

  @override
  State<OrdersListScreen> createState() => _OrdersListScreenState();
}

class _OrdersListScreenState extends State<OrdersListScreen> {
  String _activeFilter = 'NEW';
  String _searchQuery = '';
  bool _isRefreshing = false;

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
    });
    try {
      await widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data refreshed successfully'),
            duration: Duration(seconds: 1),
            backgroundColor: Color(0xFF00626A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to refresh: $e'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  List<OrderModel> get _filteredOrders {
    return widget.orders.where((order) {
      final matchesSearch = order.orderNumber.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          order.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          order.customerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          order.phone.contains(_searchQuery);

      if (!matchesSearch) return false;

      if (_activeFilter == 'NEW') {
        return order.status == OrderStatus.pending;
      } else if (_activeFilter == 'ASSIGNED') {
        return order.assignedStaffId != null &&
            order.assignedStaffId == widget.currentStaffId &&
            order.status != OrderStatus.completed &&
            order.status != OrderStatus.cancelled;
      } else if (_activeFilter == 'DELIVERED') {
        return order.status == OrderStatus.delivered;
      } else if (_activeFilter == 'COMPLETED') {
        return order.status == OrderStatus.completed;
      }
      return true;
    }).toList();
  }

  Color _getStatusBgColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.confirmed:
        return const Color(0xFFDDFBFF);
      case OrderStatus.delivered:
      case OrderStatus.completed:
        return Colors.green.shade50;
      default:
        return Colors.amber.shade50;
    }
  }

  Color _getStatusTextColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.confirmed:
        return const Color(0xFF00626A);
      case OrderStatus.delivered:
      case OrderStatus.completed:
        return Colors.green.shade800;
      default:
        return Colors.amber.shade900;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF00626A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/stafflogo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Muciriz Staff',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<Map<String, dynamic>?>(
            valueListenable: NotificationService.activeAlarm,
            builder: (context, activeAlarmData, child) {
              final pendingOrdersCount = widget.orders
                  .where((o) => o.status == OrderStatus.pending)
                  .length;
              if (pendingOrdersCount > 0 || activeAlarmData != null) {
                return AlarmIndicatorButton(
                  count: pendingOrdersCount > 0 ? pendingOrdersCount : 1,
                  onTap: _showPendingOrdersSheet,
                );
              }
              return const SizedBox.shrink();
            },
          ),
          _isRefreshing
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626A)),
                      ),
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: _handleRefresh,
                ),
        ],
      ),
      body: Column(
        children: [
          if (widget.locations.isNotEmpty)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.location_on_outlined, color: Color(0xFF00626A), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.locations
                          .map((loc) => loc['name']?.toString().trim() ?? '')
                          .where((name) => name.isNotEmpty)
                          .join(', '),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0B1C30),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 1, color: Color(0xFFBDC9CA)),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search order ID, customer name...',
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF3E494A)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip(
                        'NEW',
                        'New Orders',
                        widget.orders.where((o) => o.status == OrderStatus.pending).length,
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        'ASSIGNED',
                        'Assigned to Me',
                        widget.orders.where((o) => o.assignedStaffId != null && o.assignedStaffId == widget.currentStaffId && o.status != OrderStatus.completed && o.status != OrderStatus.cancelled).length,
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        'DELIVERED',
                        'Delivered',
                        widget.orders.where((o) => o.status == OrderStatus.delivered).length,
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        'COMPLETED',
                        'Completed',
                        widget.orders.where((o) => o.status == OrderStatus.completed).length,
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        'ALL',
                        'All Orders',
                        widget.orders.length,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _handleRefresh,
              color: const Color(0xFF00626A),
              child: _filteredOrders.isEmpty
                  ? SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Container(
                        height: MediaQuery.of(context).size.height * 0.5,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.inbox_outlined, size: 48, color: Color(0xFFBDC9CA)),
                            SizedBox(height: 12),
                            Text(
                              'No orders found',
                              style: TextStyle(color: Color(0xFF3E494A), fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _filteredOrders.length,
                    itemBuilder: (context, index) {
                      final order = _filteredOrders[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFBDC9CA), width: 1),
                        ),
                        child: InkWell(
                          onTap: () => widget.onSelectOrder(order),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Text(
                                            order.orderNumber,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                              color: Color(0xFF00626A),
                                            ),
                                          ),
                                          if (order.isPreOrder) ...[
                                            const SizedBox(width: 4),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.shade100,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                'PRE-ORDER',
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.amber.shade900,
                                                ),
                                              ),
                                            ),
                                          ],

                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _getStatusBgColor(order.status),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        order.status.nameString,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: _getStatusTextColor(order.status),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline, size: 16, color: Color(0xFF3E494A)),
                                    const SizedBox(width: 6),
                                    Text(
                                      order.customerName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        color: Color(0xFF0B1C30),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      order.phone,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF3E494A),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined, size: 16, color: Color(0xFF3E494A)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${order.addressLine1}, ${order.addressLine2}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF3E494A),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.locationName != null && order.locationName!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDDFBFF),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.storefront_outlined, size: 13, color: Color(0xFF00626A)),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            order.locationName!,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF00626A),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                if (order.notes != null && order.notes!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2F1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFF80CBC4)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.assignment_outlined, size: 14, color: Color(0xFF00626A)),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Provision List: ${order.notes}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF004D40),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (order.provisionReviewStatus != null) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: order.provisionReviewStatus == 'Accepted'
                                                  ? Colors.green.shade100
                                                  : Colors.red.shade100,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              order.provisionReviewStatus!,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: order.provisionReviewStatus == 'Accepted'
                                                    ? Colors.green.shade900
                                                    : Colors.red.shade900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (order.staffComment != null && order.staffComment!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Comment: ${order.staffComment}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF3E494A),
                                      ),
                                    ),
                                  ],
                                ],
                                const SizedBox(height: 12),
                                const Divider(height: 1, color: Color(0xFFBDC9CA)),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.access_time, size: 14, color: Color(0xFF00626A)),
                                        const SizedBox(width: 4),
                                        Text(
                                          order.dateSlot,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF00626A),
                                          ),
                                        ),
                                        if (order.isExpressDelivery) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [Color(0xFFFF3B30), Color(0xFFFF9500)],
                                              ),
                                              borderRadius: BorderRadius.circular(12),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.red.withValues(alpha: 0.3),
                                                  blurRadius: 4,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: const [
                                                Icon(
                                                  Icons.bolt,
                                                  size: 11,
                                                  color: Colors.white,
                                                ),
                                                SizedBox(width: 2),
                                                Text(
                                                  'EXPRESS',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.white,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '₹${order.totalAmount.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF00626A),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onStartShopSale,
        backgroundColor: const Color(0xFF0E7C86),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Shop Sale'),
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String title, int count) {
    final isSelected = _activeFilter == filterKey;
    final hasNewItems = count > 0 && (filterKey == 'NEW' || filterKey == 'ASSIGNED' || filterKey == 'DELIVERED');

    return ChoiceChip(
      showCheckmark: false,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: hasNewItems
                  ? Colors.red
                  : (isSelected ? Colors.white.withValues(alpha: 0.2) : Colors.grey.shade200),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: hasNewItems
                    ? Colors.white
                    : (isSelected ? Colors.white : const Color(0xFF0B1C30)),
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (hasNewItems) ...[
            const SizedBox(width: 4),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF00626A),
      backgroundColor: Colors.white,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF0B1C30),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF00626A) : const Color(0xFFBDC9CA),
        ),
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _activeFilter = filterKey;
          });
        }
      },
    );
  }

  void _showPendingOrdersSheet() {
    final pendingOrders = widget.orders
        .where((o) => o.status == OrderStatus.pending)
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: NotificationService.activeAlarm,
          builder: (context, activeAlarmData, child) {
            final isAlarmActive = activeAlarmData != null;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.notifications_active,
                              color: isAlarmActive ? Colors.red : Colors.redAccent,
                              size: 28,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pending Orders (${pendingOrders.length})',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B1C30),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (isAlarmActive) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade100),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '🚨 Alarm is currently ringing!',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () {
                                NotificationService().stopAlarm();
                              },
                              icon: const Icon(Icons.volume_off, size: 16),
                              label: const Text('Silence'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (pendingOrders.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24.0),
                        child: Center(
                          child: Text(
                            'No pending orders at the moment.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: pendingOrders.length,
                          itemBuilder: (context, index) {
                            final order = pendingOrders[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.red.withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          order.orderNumber,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF00626A),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Customer: ${order.customerName}',
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        Text(
                                          'Total: ₹${order.totalAmount.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF00626A),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(context);
                                      widget.onSelectOrder(order);
                                    },
                                    child: const Text('View & Accept'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class AlarmIndicatorButton extends StatefulWidget {
  final int count;
  final VoidCallback onTap;

  const AlarmIndicatorButton({
    Key? key,
    required this.count,
    required this.onTap,
  }) : super(key: key);

  @override
  State<AlarmIndicatorButton> createState() => _AlarmIndicatorButtonState();
}

class _AlarmIndicatorButtonState extends State<AlarmIndicatorButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _animation,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IconButton(
            icon: const Icon(
              Icons.notifications_active,
              color: Colors.redAccent,
              size: 28,
            ),
            tooltip: 'Active Alarms',
            onPressed: widget.onTap,
          ),
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Text(
                '${widget.count}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
