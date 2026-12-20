import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/shop_product.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class RegisterOrderScreen extends StatefulWidget {
  final List<ShopProductModel> products;
  final List<Map<String, dynamic>> locations;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> brands;
  final String? activeLocationId;
  final VoidCallback onBack;
  final Future<void> Function() onOrderCreated;

  const RegisterOrderScreen({
    super.key,
    required this.products,
    required this.locations,
    required this.categories,
    required this.brands,
    this.activeLocationId,
    required this.onBack,
    required this.onOrderCreated,
  });

  @override
  State<RegisterOrderScreen> createState() => _RegisterOrderScreenState();
}

class _RegisterOrderScreenState extends State<RegisterOrderScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  // Customer controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _landmarkController = TextEditingController();
  final TextEditingController _extraProvisionsController = TextEditingController();

  // Selections
  String? _selectedLocationId;
  String? _selectedStaffId;
  DateTime _selectedDate = DateTime.now();
  String? _selectedTimeId;
  String _selectedPaymentMethod = 'Cash';
  bool _isPreOrder = false;
  bool _markAsShopSale = true;
  bool _lookingUpCustomer = false;
  List<Map<String, dynamic>> _customerSuggestions = [];
  bool _isSearchingSuggestions = false;

  // Membership state
  Map<String, dynamic>? _activeMembership;
  bool _isLoadingMembership = false;

  // Search and Cart
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final Map<String, int> _cartQuantities = {};
  
  String? _selectedProductBrandId;
  String? _selectedProductCategoryId;

  // Loaded data
  List<Map<String, dynamic>> _deliveryTimes = [];
  List<Map<String, dynamic>> _staffList = [];
  bool _loadingTimes = false;
  bool _loadingStaff = false;
  bool _submitting = false;

  void _updateProductCartQty(String productId, int qty) {
    try {
      final product = widget.products.firstWhere((p) => p.id == productId);
      product.cartQty = qty;
    } catch (_) {}
  }

  Future<void> _fetchActiveMembership({String? phone, String? customerId}) async {
    if (!mounted) return;
    setState(() {
      _isLoadingMembership = true;
      _activeMembership = null;
    });
    try {
      final res = await _apiService.getCustomerActiveMembership(
        phone: phone,
        customerId: customerId,
      );
      if (!mounted) return;
      if (res != null && res['active'] == true) {
        setState(() {
          _activeMembership = res['membership'];
        });
      }
    } catch (e) {
      debugPrint('Failed to load customer membership: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMembership = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedLocationId = widget.activeLocationId ?? 
        (widget.locations.isNotEmpty ? widget.locations.first['id']?.toString() : null);
    _loadStaff();
    _loadDeliveryTimes();
    for (var product in widget.products) {
      if (product.cartQty > 0) {
        _cartQuantities[product.id] = product.cartQty;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _extraProvisionsController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStaff() async {
    setState(() => _loadingStaff = true);
    try {
      final staff = await _apiService.getStaffList();
      if (!mounted) return;
      setState(() {
        _staffList = List<Map<String, dynamic>>.from(staff);
        final myId = _apiService.userProfile?.id;
        if (myId != null) {
          final exists = _staffList.any((s) => s['id']?.toString() == myId);
          if (!exists) {
            final myName = _apiService.userProfile?.name ?? 'Me';
            _staffList.insert(0, {'id': myId, 'name': myName});
          }
          _selectedStaffId = myId;
        } else {
          _selectedStaffId = 'Unassigned';
        }
      });
    } catch (e) {
      debugPrint('Failed to load staff list: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingStaff = false);
      }
    }
  }

  Future<void> _loadDeliveryTimes() async {
    if (_selectedLocationId == null) return;
    setState(() => _loadingTimes = true);
    try {
      final times = await _apiService.getDeliveryTimes(locationId: _selectedLocationId);
      if (!mounted) return;
      setState(() {
        _deliveryTimes = times;
        if (times.isNotEmpty) {
          _selectedTimeId = times.first['id']?.toString();
        } else {
          _selectedTimeId = null;
        }
      });
    } catch (e) {
      debugPrint('Failed to load delivery times: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingTimes = false);
      }
    }
  }

  Future<void> _lookupCustomerByPhone() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a phone number to lookup.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    setState(() => _lookingUpCustomer = true);

    try {
      final results = await _apiService.searchCustomers(phone);
      if (!mounted) return;
      if (results.isNotEmpty) {
        final cust = results.firstWhere(
          (c) => c['phone'].toString().replaceAll(RegExp(r'\D'), '').contains(phone.replaceAll(RegExp(r'\D'), '')),
          orElse: () => results.first,
        );
        setState(() {
          _nameController.text = cust['name']?.toString() ?? '';
          _addressController.text = cust['deliveryAddress']?.toString() ?? '';
          _landmarkController.text = cust['nearestLandmark']?.toString() ?? '';
          if (cust['locationId'] != null) {
            final matchedLocation = widget.locations.any((loc) => loc['id']?.toString() == cust['locationId'].toString());
            if (matchedLocation) {
              _selectedLocationId = cust['locationId'].toString();
            }
          }
        });
        _fetchActiveMembership(
          phone: cust['phone']?.toString(),
          customerId: cust['id']?.toString(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Autofilled customer: ${cust['name'] ?? 'Guest'}'),
              backgroundColor: AppTheme.primaryTeal,
            ),
          );
        }
      } else {
        setState(() {
          _activeMembership = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No customer found with this phone number.'),
              backgroundColor: AppTheme.mutedText,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to lookup customer: $e'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _lookingUpCustomer = false);
      }
    }
  }

  Future<void> _searchCustomersSuggestion(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 3) {
      setState(() {
        _customerSuggestions = [];
      });
      return;
    }
    setState(() {
      _isSearchingSuggestions = true;
    });
    try {
      final results = await _apiService.searchCustomers(cleanQuery);
      if (!mounted) return;
      setState(() {
        _customerSuggestions = results;
      });
    } catch (e) {
      debugPrint('Error searching suggestions: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSearchingSuggestions = false;
        });
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primaryTeal,
              onPrimary: Colors.white,
              onSurface: AppTheme.darkText,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      if (!mounted) return;
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  List<ShopProductModel> get _filteredProductsByCategory {
    if (_selectedProductCategoryId == null) return [];
    return widget.products.where((p) {
      return p.categoryId == _selectedProductCategoryId;
    }).toList();
  }

  List<ShopProductModel> get _searchResults {
    if (_searchQuery.isEmpty) return [];
    return widget.products.where((p) {
      return p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.category.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  double get _subtotal {
    double total = 0.0;
    _cartQuantities.forEach((productId, qty) {
      final product = widget.products.firstWhere((p) => p.id == productId);
      total += product.price * qty;
    });
    return total;
  }

  double get _membershipDiscount {
    if (_activeMembership == null) return 0.0;
    final List<dynamic> allowedBrands = _activeMembership!['brands'] ?? [];
    final double discountPercent = (_activeMembership!['discountPercent'] as num?)?.toDouble() ?? 5.0;
    final double maxDiscount = (_activeMembership!['maxDiscount'] as num?)?.toDouble() ?? 0.0;
    final double discountEarned = (_activeMembership!['discountEarned'] as num?)?.toDouble() ?? 0.0;
    final double remainingLimit = maxDiscount - discountEarned;

    double discount = 0.0;
    _cartQuantities.forEach((productId, qty) {
      final product = widget.products.firstWhere((p) => p.id == productId);
      if (product.brandId != null && allowedBrands.contains(product.brandId)) {
        final double itemTotal = product.price * qty;
        final double itemDiscount = itemTotal * (discountPercent / 100.0);
        discount += itemDiscount;
      }
    });

    if (discount > remainingLimit) {
      discount = remainingLimit;
    }
    return discount;
  }

  double get _grandTotal {
    return _subtotal - _membershipDiscount;
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_cartQuantities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one product to create an order.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }
    if (_selectedLocationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fulfillment Branch is required.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }
    if (!_markAsShopSale && _selectedTimeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery Time Slot is required.'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final cartItems = _cartQuantities.entries.map((entry) {
        return {
          'productId': entry.key,
          'quantity': entry.value,
        };
      }).toList();

      final DateTime dateToPass = _markAsShopSale ? DateTime.now() : _selectedDate;
      final String formattedDate = DateFormat('yyyy-MM-dd').format(dateToPass);

      await _apiService.createAdminOrder(
        phone: _phoneController.text.trim(),
        customerName: _nameController.text.trim().isEmpty ? null : _nameController.text.trim(),
        customerAddress: _markAsShopSale ? null : (_addressController.text.trim().isEmpty ? null : _addressController.text.trim()),
        nearestLandmark: _markAsShopSale ? null : (_landmarkController.text.trim().isEmpty ? null : _landmarkController.text.trim()),
        locationId: _selectedLocationId!,
        deliveryDate: formattedDate,
        deliveryTimeId: _markAsShopSale ? null : _selectedTimeId,
        paymentMethod: _selectedPaymentMethod,
        isPreOrder: _markAsShopSale ? false : _isPreOrder,
        saleType: _markAsShopSale ? 'shopSale' : 'regular',
        staffId: _selectedStaffId == 'Unassigned' ? null : _selectedStaffId,
        notes: _markAsShopSale ? null : (_extraProvisionsController.text.trim().isEmpty ? null : _extraProvisionsController.text.trim()),
        items: cartItems,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order registered successfully!'),
          backgroundColor: AppTheme.primaryTeal,
        ),
      );

      await widget.onOrderCreated();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to register order: $e'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<ShopProductModel> selectedProducts = widget.products
        .where((p) => _cartQuantities.containsKey(p.id) && _cartQuantities[p.id]! > 0)
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Register Fresh Goods Order',
          style: TextStyle(
            color: AppTheme.darkText,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.close, color: AppTheme.darkText),
            onPressed: widget.onBack,
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      // Section 1: Customer Information
                      _buildSectionHeader('1. CUSTOMER INFORMATION'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _nameController,
                              label: 'Name (Optional)',
                              hint: 'e.g. Arun Kumar',
                              onChanged: _searchCustomersSuggestion,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildTextField(
                              controller: _phoneController,
                              label: 'Phone Number',
                              hint: 'e.g. 9876543210',
                              keyboardType: TextInputType.phone,
                              maxLength: 10,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: _searchCustomersSuggestion,
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Phone is required';
                                }
                                if (val.trim().length != 10) {
                                  return 'Must be exactly 10 digits';
                                }
                                return null;
                              },
                              suffixIcon: _lookingUpCustomer
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: Padding(
                                        padding: EdgeInsets.all(12.0),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.primaryTeal,
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      icon: const Icon(Icons.search, color: AppTheme.primaryTeal),
                                      tooltip: 'Lookup Customer',
                                      onPressed: _lookupCustomerByPhone,
                                    ),
                            ),
                          ),
                        ],
                      ),
                      if (!_markAsShopSale) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: _addressController,
                                label: 'Delivery House Address (Optional)',
                                hint: 'House name, street details..',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: _landmarkController,
                                label: 'Nearest Landmark (Optional)',
                                hint: 'Near mosque, opposite to..',
                              ),
                            ),
                          ],
                        ),
                      ],

                      if (_isLoadingMembership) ...[
                        const SizedBox(height: 12),
                        const Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.amber,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Checking membership benefits...',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.amber,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ] else if (_activeMembership != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            border: Border.all(color: Colors.amber.shade200),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.stars, color: Colors.amber, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Active Gold Membership detected! Brand-specific discounts will be applied. (Remaining limit: ₹${(double.parse(_activeMembership!['maxDiscount'].toString()) - double.parse(_activeMembership!['discountEarned'].toString())).toStringAsFixed(2)})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Section 2: Logistics & Delivery
                      _buildSectionHeader('2. LOGISTICS & DELIVERY'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDropdownField<String>(
                              label: 'Fulfillment Branch',
                              value: _selectedLocationId,
                              items: widget.locations.map((loc) {
                                return DropdownMenuItem<String>(
                                  value: loc['id']?.toString(),
                                  child: Text(loc['name']?.toString() ?? ''),
                                );
                              }).toList(),
                              onChanged: null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildDropdownField<String>(
                              label: 'Payment Method',
                              value: _selectedPaymentMethod,
                              items: const [
                                DropdownMenuItem<String>(
                                  value: 'Cash',
                                  child: Text('Cash'),
                                ),
                                DropdownMenuItem<String>(
                                  value: 'UPI',
                                  child: Text('UPI'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedPaymentMethod = val;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: _markAsShopSale,
                                    activeColor: AppTheme.primaryTeal,
                                    onChanged: (val) {
                                      setState(() {
                                        _markAsShopSale = val ?? false;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'MARK AS SHOP SALE',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: AppTheme.darkText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      if (!_markAsShopSale) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDropdownField<String>(
                                label: 'Assigned Staff Member (Optional)',
                                value: _selectedStaffId,
                                isLoading: _loadingStaff,
                                items: [
                                  const DropdownMenuItem<String>(
                                    value: 'Unassigned',
                                    child: Text('Unassigned'),
                                  ),
                                  ..._staffList.map((s) {
                                    return DropdownMenuItem<String>(
                                      value: s['id']?.toString(),
                                      child: Text(s['name']?.toString() ?? ''),
                                    );
                                  }),
                                ],
                                onChanged: (val) {
                                  setState(() {
                                    _selectedStaffId = val;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Target Delivery Date',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: AppTheme.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () => _selectDate(context),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: AppTheme.borderGrey),
                                        borderRadius: BorderRadius.circular(8),
                                        color: AppTheme.lightBackground,
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            DateFormat('dd/MM/yyyy').format(_selectedDate),
                                            style: const TextStyle(
                                              color: AppTheme.darkText,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            color: AppTheme.primaryTeal,
                                            size: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDropdownField<String>(
                                label: 'Time Slot',
                                value: _selectedTimeId,
                                isLoading: _loadingTimes,
                                items: _deliveryTimes.map((t) {
                                  return DropdownMenuItem<String>(
                                    value: t['id']?.toString(),
                                    child: Text(t['label']?.toString() ?? ''),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  setState(() {
                                    _selectedTimeId = val;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Checkbox(
                                          value: _isPreOrder,
                                          activeColor: AppTheme.primaryTeal,
                                          onChanged: (val) {
                                            setState(() {
                                              _isPreOrder = val ?? false;
                                            });
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'IS PRE-ORDER',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: AppTheme.darkText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _extraProvisionsController,
                          label: 'Provision List (Optional)',
                          hint: 'Add any provision items needed with this order...',
                          maxLines: 2,
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Section 3: ADD ADDITIONAL PRODUCTS
                      _buildSectionHeader('3. ADD ADDITIONAL PRODUCTS'),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search products globally...',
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
                          if (_searchQuery.isNotEmpty) ...[
                            if (_searchResults.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Card(
                                elevation: 2,
                                child: Container(
                                  constraints: const BoxConstraints(maxHeight: 200),
                                  child: ListView.builder(
                                    shrinkWrap: true,
                                    itemCount: _searchResults.length,
                                    itemBuilder: (context, index) {
                                      final p = _searchResults[index];
                                      return ListTile(
                                        title: Text(p.name),
                                        subtitle: Text('₹${p.price.toStringAsFixed(0)} / ${p.unit}'),
                                        trailing: const Icon(Icons.add, color: AppTheme.primaryTeal),
                                        onTap: () {
                                          setState(() {
                                            final newQty = (_cartQuantities[p.id] ?? 0) + 1;
                                            _cartQuantities[p.id] = newQty;
                                            _updateProductCartQty(p.id, newQty);
                                            _searchQuery = '';
                                            _searchController.clear();
                                          });
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                            if (_searchResults.isEmpty) ...[
                              const SizedBox(height: 8),
                              Card(
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.red.shade100, width: 1),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline, color: Colors.red.shade700, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Product "$_searchQuery" is unavailable',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: Colors.red.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                          
                          if (_searchQuery.isEmpty) ...[
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDropdownField<String>(
                                    label: 'Select Brand',
                                    value: _selectedProductBrandId,
                                    items: widget.brands.map((brand) {
                                      return DropdownMenuItem<String>(
                                        value: brand['id']?.toString(),
                                        child: Text(brand['name']?.toString() ?? ''),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      setState(() {
                                        _selectedProductBrandId = val;
                                        _selectedProductCategoryId = null; // Reset category
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDropdownField<String>(
                                    label: 'Select Category',
                                    value: _selectedProductCategoryId,
                                    items: _selectedProductBrandId == null
                                        ? []
                                        : widget.categories
                                            .where((cat) => cat['brandId']?.toString() == _selectedProductBrandId)
                                            .map((cat) {
                                          return DropdownMenuItem<String>(
                                            value: cat['id']?.toString(),
                                            child: Text(cat['name']?.toString() ?? ''),
                                          );
                                        }).toList(),
                                    onChanged: _selectedProductBrandId == null
                                        ? (_) {}
                                        : (val) {
                                            setState(() {
                                              _selectedProductCategoryId = val;
                                            });
                                          },
                                  ),
                                ),
                              ],
                            ),
                            if (_selectedProductCategoryId != null) ...[
                              const SizedBox(height: 16),
                              const Text(
                                'AVAILABLE PRODUCTS:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.darkText,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (_filteredProductsByCategory.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16.0),
                                  child: Center(
                                    child: Text(
                                      'No products available in this category.',
                                      style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
                                    ),
                                  ),
                                )
                              else
                                ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _filteredProductsByCategory.length,
                                  itemBuilder: (context, index) {
                                    final p = _filteredProductsByCategory[index];
                                    final qty = _cartQuantities[p.id] ?? 0;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8F9FF),
                                        border: Border.all(color: AppTheme.borderGrey),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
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
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Rate: ₹${p.price.toStringAsFixed(0)} / ${p.unit} | Stock: ${p.stockCount}',
                                                  style: const TextStyle(
                                                    color: AppTheme.mutedText,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (qty == 0)
                                            ElevatedButton(
                                              onPressed: p.stockCount <= 0
                                                  ? null
                                                  : () {
                                                      setState(() {
                                                        _cartQuantities[p.id] = 1;
                                                        _updateProductCartQty(p.id, 1);
                                                      });
                                                    },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppTheme.primaryTeal,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              ),
                                              child: const Text('Add', style: TextStyle(fontSize: 12)),
                                            )
                                          else
                                            Row(
                                              children: [
                                                IconButton(
                                                  icon: const Icon(Icons.remove, size: 18),
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                  onPressed: () {
                                                    setState(() {
                                                      if (qty > 1) {
                                                        _cartQuantities[p.id] = qty - 1;
                                                        _updateProductCartQty(p.id, qty - 1);
                                                      } else {
                                                        _cartQuantities.remove(p.id);
                                                        _updateProductCartQty(p.id, 0);
                                                      }
                                                    });
                                                  },
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '$qty',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                IconButton(
                                                  icon: const Icon(Icons.add, size: 18),
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                  onPressed: () {
                                                    setState(() {
                                                      _cartQuantities[p.id] = qty + 1;
                                                      _updateProductCartQty(p.id, qty + 1);
                                                    });
                                                  },
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ],
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Selected Items header
                      const Text(
                        'SELECTED ITEMS:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkText,
                        ),
                      ),
                      const SizedBox(height: 8),

                      if (selectedProducts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Center(
                            child: Text(
                              'No products selected yet.',
                              style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
                            ),
                          ),
                        ),
                      if (selectedProducts.isNotEmpty)
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: selectedProducts.length,
                          itemBuilder: (context, index) {
                            final p = selectedProducts[index];
                            final qty = _cartQuantities[p.id] ?? 0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8F9FF),
                                border: Border.all(color: AppTheme.borderGrey),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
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
                                        const SizedBox(height: 4),
                                        Text(
                                          'Rate: ₹${p.price.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            color: AppTheme.mutedText,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove, size: 18),
                                        onPressed: () {
                                          setState(() {
                                            if (qty > 1) {
                                              _cartQuantities[p.id] = qty - 1;
                                              _updateProductCartQty(p.id, qty - 1);
                                            } else {
                                              _cartQuantities.remove(p.id);
                                              _updateProductCartQty(p.id, 0);
                                            }
                                          });
                                        },
                                      ),
                                      Text(
                                        '$qty',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 18),
                                        onPressed: () {
                                          setState(() {
                                            _cartQuantities[p.id] = qty + 1;
                                            _updateProductCartQty(p.id, qty + 1);
                                          });
                                        },
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppTheme.errorRed, size: 18),
                                        onPressed: () {
                                          setState(() {
                                            _cartQuantities.remove(p.id);
                                            _updateProductCartQty(p.id, 0);
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                      const SizedBox(height: 16),

                      // Pricing Summary box
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3FBFB),
                          border: Border.all(color: const Color(0xFFB5E0E4)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Subtotal:',
                                  style: TextStyle(
                                    color: AppTheme.darkText,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '₹${_subtotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.darkText,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            if (_activeMembership != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Membership Discount:',
                                        style: TextStyle(
                                          color: Colors.green,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade100,
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: Colors.amber.shade300),
                                        ),
                                        child: const Text(
                                          'GOLD',
                                          style: TextStyle(
                                            color: Colors.amber,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '-₹${_membershipDiscount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 8),
                            const Divider(color: Color(0xFFB5E0E4)),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'GRAND TOTAL:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryTeal,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '₹${_grandTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryTeal,
                                    fontSize: 18,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_customerSuggestions.isNotEmpty)
                    Positioned(
                      top: 105,
                      left: 0,
                      right: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        constraints: const BoxConstraints(maxHeight: 250),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _customerSuggestions.length,
                          separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF3F4F6)),
                          itemBuilder: (context, index) {
                            final cust = _customerSuggestions[index];
                            final name = cust['name']?.toString() ?? 'No Name';
                            final phone = cust['phone']?.toString() ?? 'No Phone';
                            final address = cust['deliveryAddress']?.toString() ?? '';
                            final landmark = cust['nearestLandmark']?.toString() ?? '';
                            
                            String subtitle = address;
                            if (landmark.isNotEmpty) {
                              if (subtitle.isNotEmpty) {
                                subtitle += ' (Near: $landmark)';
                              } else {
                                subtitle = 'Near: $landmark';
                              }
                            }

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _nameController.text = cust['name']?.toString() ?? '';
                                  String phoneVal = cust['phone']?.toString() ?? '';
                                  if (phoneVal.startsWith('+91')) {
                                    phoneVal = phoneVal.substring(3);
                                  } else if (phoneVal.startsWith('+')) {
                                    phoneVal = phoneVal.substring(1);
                                  }
                                  _phoneController.text = phoneVal;
                                  _addressController.text = cust['deliveryAddress']?.toString() ?? '';
                                  _landmarkController.text = cust['nearestLandmark']?.toString() ?? '';
                                  if (cust['locationId'] != null) {
                                    final matchedLocation = widget.locations.any((loc) => loc['id']?.toString() == cust['locationId'].toString());
                                    if (matchedLocation) {
                                      _selectedLocationId = cust['locationId'].toString();
                                    }
                                  }
                                  _customerSuggestions = [];
                                });
                                _fetchActiveMembership(
                                  phone: cust['phone']?.toString(),
                                  customerId: cust['id']?.toString(),
                                );
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: Color(0xFF111827),
                                          ),
                                        ),
                                        Text(
                                          phone,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: Color(0xFF6B7280),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        subtitle,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF9CA3AF),
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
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
            ),
          ),

              // Bottom buttons
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: AppTheme.borderGrey, width: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: widget.onBack,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.borderGrey),
                          foregroundColor: AppTheme.darkText,
                        ),
                        child: const Text('Discard'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _submitOrder,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryTeal,
                          foregroundColor: Colors.white,
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Create Order'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryTeal,
            fontSize: 12,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1, color: AppTheme.borderGrey),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    Widget? suffixIcon,
    int? maxLength,
    int maxLines = 1,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: AppTheme.darkText,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppTheme.mutedText, fontSize: 13),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            suffixIcon: suffixIcon,
          ),
          style: const TextStyle(fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
    bool isLoading = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: AppTheme.darkText,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          items: isLoading
              ? [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Loading...'),
                  )
                ]
              : items,
          onChanged: isLoading ? null : onChanged,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          style: const TextStyle(color: AppTheme.darkText, fontSize: 14),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primaryTeal),
          borderRadius: BorderRadius.circular(8),
        ),
      ],
    );
  }
}
