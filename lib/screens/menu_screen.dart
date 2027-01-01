import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MenuScreen extends StatelessWidget {
  final VoidCallback onOpenOrders;
  final VoidCallback onStartShopSale;
  final VoidCallback onOpenMiscPurchases;
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenAddProduct;
  final VoidCallback onOpenSettings;

  const MenuScreen({
    Key? key,
    required this.onOpenOrders,
    required this.onStartShopSale,
    required this.onOpenMiscPurchases,
    required this.onOpenInventory,
    required this.onOpenAddProduct,
    required this.onOpenSettings,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> menuItems = [
      {
        'title': 'Orders',
        'subtitle': 'View & manage orders',
        'icon': Icons.list_alt_outlined,
        'color': const Color(0xFFE0F2F1),
        'iconColor': AppTheme.primaryTeal,
        'action': onOpenOrders,
      },
      {
        'title': 'Shop Sale',
        'subtitle': 'Counter sale checkout',
        'icon': Icons.shopping_cart_outlined,
        'color': const Color(0xFFE8F5E9),
        'iconColor': Colors.green.shade700,
        'action': onStartShopSale,
      },
      {
        'title': 'Misc Purchases',
        'subtitle': 'Log expenses & bills',
        'icon': Icons.receipt_long_outlined,
        'color': const Color(0xFFFFF3E0),
        'iconColor': Colors.orange.shade800,
        'action': onOpenMiscPurchases,
      },
      {
        'title': 'Inventory',
        'subtitle': 'Manage stock & supply',
        'icon': Icons.inventory_2_outlined,
        'color': const Color(0xFFEDE7F6),
        'iconColor': Colors.deepPurple.shade700,
        'action': onOpenInventory,
      },
      {
        'title': 'Add Product',
        'subtitle': 'Add item to catalog',
        'icon': Icons.add_box_outlined,
        'color': const Color(0xFFFCE4EC),
        'iconColor': Colors.pink.shade700,
        'action': onOpenAddProduct,
      },
      {
        'title': 'Profile Settings',
        'subtitle': 'Alerts, legal & preferences',
        'icon': Icons.settings_outlined,
        'color': const Color(0xFFE3F2FD),
        'iconColor': Colors.blue.shade700,
        'action': onOpenSettings,
      },
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Operations Menu'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick Actions',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.darkText,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Access all hub management tools and logging functions below.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.mutedText,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.15,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: menuItems.length,
                  itemBuilder: (context, index) {
                    final item = menuItems[index];
                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200, width: 1),
                      ),
                      child: InkWell(
                        onTap: item['action'],
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Icon container
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: item['color'],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  item['icon'],
                                  color: item['iconColor'],
                                  size: 24,
                                ),
                              ),
                              // Text descriptions
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['title'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.darkText,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item['subtitle'],
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
            ],
          ),
        ),
      ),
    );
  }
}
