import 'package:flutter/material.dart';
import '../models/shop_product.dart';

class ShopSaleScreen extends StatefulWidget {
  final List<ShopProductModel> products;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> brands;
  final VoidCallback onBack;
  final VoidCallback onProceedToCheckout;

  const ShopSaleScreen({
    Key? key,
    required this.products,
    required this.categories,
    required this.brands,
    required this.onBack,
    required this.onProceedToCheckout,
  }) : super(key: key);

  @override
  State<ShopSaleScreen> createState() => _ShopSaleScreenState();
}

class _ShopSaleScreenState extends State<ShopSaleScreen> {
  String? _selectedBrandId;
  String? _selectedCategory;
  String _searchQuery = '';

  List<Map<String, dynamic>> get _filteredCategories {
    if (_selectedBrandId == null) {
      return widget.categories;
    }
    return widget.categories
        .where((c) => c['brandId']?.toString() == _selectedBrandId)
        .toList();
  }

  List<String> get _categories {
    final list = _filteredCategories.map((c) => c['name']?.toString() ?? '').toSet().toList();
    list.removeWhere((c) => c.trim().isEmpty);
    return list;
  }

  List<ShopProductModel> get _filteredProducts {
    final categories = _categories;
    if (categories.isEmpty) return [];
    final String activeCategory = (_selectedCategory != null && categories.contains(_selectedCategory))
        ? _selectedCategory!
        : categories.first;
    return widget.products.where((p) {
      final matchesBrand = _selectedBrandId == null || p.brandId == _selectedBrandId;
      final matchesCategory = p.category == activeCategory;
      final matchesSearch = p.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesBrand && matchesCategory && matchesSearch;
    }).toList();
  }

  int get _cartTotalItems {
    return widget.products.fold(0, (sum, p) => sum + p.cartQty);
  }

  double get _cartTotalPrice {
    return widget.products.fold(0.0, (sum, p) => sum + (p.price * p.cartQty));
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final String? activeCategory = (categories.isNotEmpty)
        ? ((_selectedCategory != null && categories.contains(_selectedCategory))
            ? _selectedCategory!
            : categories.first)
        : null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: const Text('Shop Sale POS'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: const InputDecoration(
                    hintText: 'Search product name...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BRAND',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.grey.shade600,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                value: _selectedBrandId,
                                isExpanded: true,
                                icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                                hint: const Text('All Brands'),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('All Brands'),
                                  ),
                                  ...widget.brands.map((b) {
                                    return DropdownMenuItem<String?>(
                                      value: b['id']?.toString(),
                                      child: Text(b['name']?.toString() ?? ''),
                                    );
                                  }),
                                ],
                                onChanged: (val) {
                                  setState(() {
                                    _selectedBrandId = val;
                                    _selectedCategory = null;
                                  });
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (categories.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CATEGORY',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.grey.shade600,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String?>(
                                  value: activeCategory,
                                  isExpanded: true,
                                  icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                                  items: categories.map((cat) {
                                    return DropdownMenuItem<String?>(
                                      value: cat,
                                      child: Text(cat),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedCategory = val);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _filteredProducts.isEmpty
                ? const Center(
                    child: Text(
                      'No products in this category',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.72,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _filteredProducts.length,
                    itemBuilder: (context, index) {
                      final product = _filteredProducts[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: product.image.startsWith('http')
                                        ? Image.network(
                                            product.image,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Container(
                                              color: Colors.grey.shade200,
                                              child: const Icon(Icons.image, size: 40),
                                            ),
                                          )
                                        : Image.asset(
                                            product.image,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Container(
                                              color: Colors.grey.shade200,
                                              child: const Icon(Icons.image, size: 40),
                                            ),
                                          ),
                                  ),
                                  if (product.stockStatus == StockStatus.lowStock)
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.shade700,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'LOW STOCK',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    product.brandName,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${product.price.toStringAsFixed(0)} / ${product.unit}',
                                    style: const TextStyle(
                                      color: Color(0xFF00626A),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (product.cartQty == 0)
                                    SizedBox(
                                      width: double.infinity,
                                      height: 32,
                                      child: OutlinedButton(
                                        onPressed: () {
                                          setState(() {
                                            product.cartQty = 1;
                                          });
                                        },
                                        style: OutlinedButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                        ),
                                        child: const Text('Add to Cart', style: TextStyle(fontSize: 12)),
                                      ),
                                    )
                                  else
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                                          onPressed: () {
                                            setState(() {
                                              if (product.cartQty > 0) product.cartQty--;
                                            });
                                          },
                                        ),
                                        Text(
                                          '${product.cartQty}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline, size: 20),
                                          onPressed: () {
                                            setState(() {
                                              product.cartQty++;
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (_cartTotalItems > 0)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_cartTotalItems ITEMS IN CART',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3E494A),
                          ),
                        ),
                        Text(
                          '₹${_cartTotalPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF00626A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: widget.onProceedToCheckout,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0E7C86),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    ),
                    child: const Row(
                      children: [
                        Text('Proceed to Pay'),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
