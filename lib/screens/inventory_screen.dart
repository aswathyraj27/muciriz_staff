import 'package:flutter/material.dart';
import '../models/shop_product.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'package:intl/intl.dart';

class InventoryScreen extends StatefulWidget {
  final List<ShopProductModel> products;
  final List<Map<String, dynamic>> locations;
  final String? activeLocationId;
  final VoidCallback onBack;
  final ApiService apiService;
  final Future<void> Function() onRefreshData;

  const InventoryScreen({
    Key? key,
    required this.products,
    required this.locations,
    required this.activeLocationId,
    required this.onBack,
    required this.apiService,
    required this.onRefreshData,
  }) : super(key: key);

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final Map<String, TextEditingController> _qtyControllers = {};

  String _searchQuery = '';
  List<Map<String, dynamic>> _procurementLogs = [];
  bool _loadingLogs = false;

  // Procurement Modal state
  String? _selectedProductId;
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _quantityReceivedController = TextEditingController();
  final TextEditingController _grossWeightController = TextEditingController();
  final TextEditingController _netWeightController = TextEditingController();
  bool _isGlobalBranch = false;
  final Set<String> _selectedBranches = {};
  bool _submittingProcurement = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1) {
        _loadProcurementLogs();
      }
    });

    // Initialize text controllers for quick restock
    for (var p in widget.products) {
      _qtyControllers[p.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    for (var ctrl in _qtyControllers.values) {
      ctrl.dispose();
    }
    _costController.dispose();
    _quantityReceivedController.dispose();
    _grossWeightController.dispose();
    _netWeightController.dispose();
    super.dispose();
  }

  Future<void> _loadProcurementLogs() async {
    setState(() {
      _loadingLogs = true;
    });
    try {
      final logs = await widget.apiService.getProcurementPurchases();
      if (!mounted) return;
      setState(() {
        _procurementLogs = logs;
        _loadingLogs = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingLogs = false;
        });
      }
      debugPrint('Failed to load procurement logs: $e');
    }
  }

  Future<void> _adjustStock(ShopProductModel product) async {
    final qtyStr = _qtyControllers[product.id]?.text.trim() ?? '';
    if (qtyStr.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a quantity value.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    final adjustment = int.tryParse(qtyStr);
    if (adjustment == null || adjustment == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid non-zero adjustment.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    if (widget.activeLocationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active hub selected.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    // Show loading
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Adjusting stock...'), duration: Duration(seconds: 1)),
    );

    try {
      await widget.apiService.updateStock(
        productId: product.id,
        locationId: widget.activeLocationId!,
        delta: adjustment,
      );

      _qtyControllers[product.id]?.clear();
      await widget.onRefreshData();

      if (mounted) {
        final sign = adjustment > 0 ? '+' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock for ${product.name} adjusted by $sign$adjustment units.'),
            backgroundColor: AppTheme.primaryAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to adjust stock: $e'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    }
  }

  void _submitProcurementModal(StateSetter setModalState) async {
    if (_selectedProductId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a product.'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    final costStr = _costController.text.trim();
    final qtyStr = _quantityReceivedController.text.trim();
    final grossWStr = _grossWeightController.text.trim();
    final netWStr = _netWeightController.text.trim();

    final cost = double.tryParse(costStr);
    final qty = int.tryParse(qtyStr);
    final grossW = int.tryParse(grossWStr);
    final netW = int.tryParse(netWStr);

    if (cost == null || cost <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid cost price.'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid quantity received.'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    if (grossW == null || grossW <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid gross weight (g).'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    if (netW == null || netW <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid net weight (g).'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    if (!_isGlobalBranch && _selectedBranches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one branch.'), backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    setModalState(() {
      _submittingProcurement = true;
    });
    setState(() {});

    try {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

      await widget.apiService.createProcurementPurchase(
        productId: _selectedProductId!,
        locationIds: _selectedBranches.toList(),
        purchaseRate: cost,
        quantityPurchased: qty,
        supplierName: 'Supply Procurement',
        purchaseDate: todayStr,
        grossWeight: grossW,
        netWeight: netW,
      );

      await widget.onRefreshData();
      if (_tabController.index == 1) {
        await _loadProcurementLogs();
      }

      if (mounted) {
        Navigator.of(context).pop(); // Close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Supply procurement logged successfully.'),
            backgroundColor: AppTheme.primaryTeal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to log procurement: $e'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setModalState(() {
          _submittingProcurement = false;
        });
        setState(() {});
      }
    }
  }

  void _showRecordProcurementDialog() {
    // Reset state
    _selectedProductId = widget.products.isNotEmpty ? widget.products.first.id : null;
    _costController.clear();
    _quantityReceivedController.clear();
    _grossWeightController.clear();
    _netWeightController.clear();
    _isGlobalBranch = false;
    _selectedBranches.clear();
    if (widget.activeLocationId != null) {
      _selectedBranches.add(widget.activeLocationId!);
    }

    if (_selectedProductId != null) {
      final selectedProd = widget.products.firstWhere((p) => p.id == _selectedProductId);
      if (selectedProd.grossWeight != null) {
        _grossWeightController.text = selectedProd.grossWeight.toString();
      }
      if (selectedProd.netWeight != null) {
        _netWeightController.text = selectedProd.netWeight.toString();
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Record Supply Procurement Purchase',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.darkText,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: AppTheme.mutedText),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Product selection dropdown
                        const Text(
                          'Product Item to Restock',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.darkText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: _selectedProductId,
                          isExpanded: true,
                          items: widget.products.map((p) {
                            return DropdownMenuItem<String>(
                              value: p.id,
                              child: Text(
                                '${p.name.toUpperCase()} - ${p.category}',
                                style: const TextStyle(fontSize: 13, color: AppTheme.darkText),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setModalState(() {
                              _selectedProductId = val;
                              if (val != null) {
                                final selectedProd = widget.products.firstWhere((p) => p.id == val);
                                if (selectedProd.grossWeight != null) {
                                  _grossWeightController.text = selectedProd.grossWeight.toString();
                                } else {
                                  _grossWeightController.clear();
                                }
                                if (selectedProd.netWeight != null) {
                                  _netWeightController.text = selectedProd.netWeight.toString();
                                } else {
                                  _netWeightController.clear();
                                }
                              }
                            });
                          },
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Cost Price and Quantity Row
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Cost Price (₹)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _costController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(
                                      hintText: 'e.g. 350',
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Quantity Received',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _quantityReceivedController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      hintText: 'e.g. 30',
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Gross Weight and Net Weight Row
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Gross Weight (g)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _grossWeightController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      hintText: 'e.g. 1000',
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Net Weight (g)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _netWeightController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      hintText: 'e.g. 1000',
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Target Branches Checkbox Area
                        const Text(
                          'TARGET BRANCHES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.mutedText,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),                        // Target Branches restricted strictly to assigned locations
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppTheme.borderGrey),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: widget.locations.length <= 1
                              ? Builder(
                                  builder: (context) {
                                    final loc = widget.locations.isNotEmpty
                                        ? widget.locations.first
                                        : <String, dynamic>{};
                                    final locName = loc['name']?.toString() ?? 'My Branch';
                                    return Row(
                                      children: [
                                        Checkbox(
                                          value: true,
                                          onChanged: null,
                                          activeColor: AppTheme.primaryTeal,
                                        ),
                                        Expanded(
                                          child: Text(
                                            locName,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.darkText,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                )
                              : Column(
                                  children: widget.locations.map((loc) {
                                    final locId = loc['id']?.toString() ?? '';
                                    final locName = loc['name']?.toString() ?? 'Branch';
                                    final isChecked = _selectedBranches.contains(locId);
                                    return CheckboxListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                      activeColor: AppTheme.primaryTeal,
                                      value: isChecked,
                                      title: Text(
                                        locName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.darkText,
                                        ),
                                      ),
                                      onChanged: (val) {
                                        setModalState(() {
                                          if (val == true) {
                                            _selectedBranches.add(locId);
                                          } else {
                                            _selectedBranches.remove(locId);
                                          }
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                        ),
                        const SizedBox(height: 24),

                        // Footer Action Buttons
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: _submittingProcurement ? null : () => _submitProcurementModal(setModalState),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryTeal,
                                foregroundColor: Colors.white,
                              ),
                              child: _submittingProcurement
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Log Procurement'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter products list based on search query
    final filteredProducts = widget.products.where((p) {
      return p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.category.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: const Text('Inventory Panel'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryTeal,
          unselectedLabelColor: AppTheme.mutedText,
          indicatorColor: AppTheme.primaryTeal,
          tabs: const [
            Tab(text: 'Stock Management'),
            Tab(text: 'Update stock'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Stock Management
          Column(
            children: [
              // Search input
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search stock...',
                    prefixIcon: const Icon(Icons.search, color: AppTheme.mutedText),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                _searchQuery = '';
                                _searchController.clear();
                              });
                            },
                          )
                        : null,
                  ),
                ),
              ),

              // Product list
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await widget.onRefreshData();
                  },
                  child: filteredProducts.isEmpty
                      ? const Center(
                          child: Text(
                            'No items match your search.',
                            style: TextStyle(color: AppTheme.mutedText),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          itemCount: filteredProducts.length,
                          itemBuilder: (context, index) {
                            final p = filteredProducts[index];
                            final controller = _qtyControllers[p.id] ??= TextEditingController();

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Row(
                                  children: [
                                    // Image
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppTheme.cyanContainer,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.inventory_2_outlined,
                                        color: AppTheme.primaryTeal,
                                      ),
                                    ),
                                    const SizedBox(width: 12),

                                    // Name and stock count
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: AppTheme.darkText,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            p.category,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.mutedText,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: p.stockCount == 0
                                                      ? AppTheme.errorRed.withValues(alpha: 0.1)
                                                      : (p.stockCount <= 5
                                                          ? Colors.orange.withValues(alpha: 0.1)
                                                          : AppTheme.primaryTeal.withValues(alpha: 0.1)),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '${p.stockCount} units',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 11,
                                                    color: p.stockCount == 0
                                                        ? AppTheme.errorRed
                                                        : (p.stockCount <= 5
                                                            ? Colors.orange.shade800
                                                            : AppTheme.primaryTeal),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Quick Restock controls
                                    Row(
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          height: 38,
                                          child: TextField(
                                            controller: controller,
                                            keyboardType: TextInputType.number,
                                            style: const TextStyle(fontSize: 13),
                                            textAlign: TextAlign.center,
                                            decoration: InputDecoration(
                                              hintText: 'Qty',
                                              contentPadding: EdgeInsets.zero,
                                              fillColor: Colors.grey.shade100,
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          height: 38,
                                          child: ElevatedButton(
                                            onPressed: () => _adjustStock(p),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppTheme.primaryTeal,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                            ),
                                            child: const Text(
                                              'ADJUST',
                                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),

          // TAB 2: Purchase Records
          // TAB 2: Purchase Records
          RefreshIndicator(
            onRefresh: _loadProcurementLogs,
            child: _loadingLogs
                ? const Center(child: CircularProgressIndicator())
                : _procurementLogs.isEmpty
                    ? const Center(
                        child: Text(
                          'No procurement purchases found.',
                          style: TextStyle(color: AppTheme.mutedText),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16.0),
                        itemCount: _procurementLogs.length,
                        itemBuilder: (context, index) {
                          final log = _procurementLogs[index];
                          final pName = log['productName']?.toString() ?? 'Unknown Item';
                          final rate = double.tryParse(log['purchaseRate']?.toString() ?? '') ?? 0.0;
                          final qty = int.tryParse(log['quantityPurchased']?.toString() ?? '') ?? 0;
                          final locName = log['locationName']?.toString() ?? 'All';
                          final pDate = log['purchaseDate']?.toString() ?? '';
                          String displayDate = pDate;
                          if (displayDate.contains('T')) {
                            displayDate = displayDate.split('T')[0];
                          }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppTheme.cyanContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.receipt_long, color: AppTheme.primaryTeal),
                              ),
                              title: Text(
                                pName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Text(
                                'Qty: $qty units | Hub: $locName\nDate: $displayDate',
                                style: const TextStyle(fontSize: 12),
                              ),
                              isThreeLine: true,
                              trailing: Text(
                                '₹${(rate * qty).toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showRecordProcurementDialog,
        backgroundColor: AppTheme.primaryAccent,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
