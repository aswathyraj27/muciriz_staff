import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/product_submission.dart';

class AddProductScreen extends StatefulWidget {
  final List<ProductSubmissionModel> submissions;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> brands;
  final List<Map<String, dynamic>> locations;
  final VoidCallback onBack;
  final Future<bool> Function({
    required String name,
    required String categoryId,
    required String brandId,
    required double price,
    required double basePrice,
    required int grossWeight,
    required int netWeight,
    required bool gstApplicable,
    required int gstPercent,
    required List<String> locationIds,
    required Map<String, int> branchStocks,
    String? localImagePath,
  }) onSubmitProduct;

  const AddProductScreen({
    Key? key,
    required this.submissions,
    required this.categories,
    required this.brands,
    required this.locations,
    required this.onBack,
    required this.onSubmitProduct,
  }) : super(key: key);

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _nameController = TextEditingController();
  final _grossWeightController = TextEditingController();
  final _netWeightController = TextEditingController();
  final _priceController = TextEditingController();
  final _basePriceController = TextEditingController();
  final _initialStockController = TextEditingController(text: '10');

  String? _selectedCategoryId;
  String? _selectedBrandId;
  int _selectedGstPercent = 0;
  bool _isSubmitting = false;
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking image: $e')),
        );
      }
    }
  }

  final Set<String> _activeBranches = {};
  final Map<String, TextEditingController> _branchStocks = {};

  @override
  void initState() {
    super.initState();
    if (widget.brands.isNotEmpty) {
      _selectedBrandId = widget.brands.first['id']?.toString();
    }
    if (_selectedBrandId != null) {
      final matchedCats = widget.categories.where((cat) => cat['brandId']?.toString() == _selectedBrandId).toList();
      if (matchedCats.isNotEmpty) {
        _selectedCategoryId = matchedCats.first['id']?.toString();
      }
    } else if (widget.categories.isNotEmpty) {
      _selectedCategoryId = widget.categories.first['id']?.toString();
    }
    
    // By default, select all branches as active
    for (var loc in widget.locations) {
      final locId = loc['id']?.toString();
      if (locId != null) {
        _activeBranches.add(locId);
        _branchStocks[locId] = TextEditingController(text: '0');
        _branchStocks[locId]!.addListener(_onBranchStockChanged);
      }
    }
    _initialStockController.addListener(_onInitialStockChanged);
  }

  void _onBranchStockChanged() {
    setState(() {}); // Rebuild to update "Total Allocated"
  }

  void _onInitialStockChanged() {
    setState(() {}); // Rebuild to update "Total Allocated"
  }

  int _calculateTotalAllocated() {
    int total = 0;
    for (var locId in _activeBranches) {
      final controller = _branchStocks[locId];
      if (controller != null) {
        total += int.tryParse(controller.text) ?? 0;
      }
    }
    return total;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _grossWeightController.dispose();
    _netWeightController.dispose();
    _priceController.dispose();
    _basePriceController.dispose();
    _initialStockController.removeListener(_onInitialStockChanged);
    _initialStockController.dispose();
    for (var controller in _branchStocks.values) {
      controller.removeListener(_onBranchStockChanged);
      controller.dispose();
    }
    super.dispose();
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 12),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Color(0xFF374151),
        ),
      ),
    );
  }

  InputDecoration _getInputDecoration({required String hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFF007A87), width: 1.5),
      ),
    );
  }

  Widget _buildActiveBranchesField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Active Branches'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD1D5DB)),
            borderRadius: BorderRadius.circular(6),
            color: Colors.white,
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _activeBranches.map((locId) {
                    final loc = widget.locations.firstWhere(
                      (l) => l['id']?.toString() == locId,
                      orElse: () => {'name': 'Unknown'},
                    );
                    final locName = loc['name']?.toString() ?? 'Unknown';
                    return Chip(
                      label: Text(
                        locName,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF00626A)),
                      ),
                      backgroundColor: const Color(0xFFE6F4F5),
                      deleteIcon: const Icon(Icons.close, size: 14, color: Color(0xFF00626A)),
                      onDeleted: () {
                        setState(() {
                          _activeBranches.remove(locId);
                        });
                      },
                      padding: EdgeInsets.zero,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }).toList(),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                onSelected: (locId) {
                  setState(() {
                    if (_activeBranches.contains(locId)) {
                      _activeBranches.remove(locId);
                    } else {
                      _activeBranches.add(locId);
                      if (!_branchStocks.containsKey(locId)) {
                        _branchStocks[locId] = TextEditingController(text: '0');
                        _branchStocks[locId]!.addListener(_onBranchStockChanged);
                      }
                    }
                  });
                },
                itemBuilder: (context) {
                  return widget.locations.map((loc) {
                    final locId = loc['id']?.toString() ?? '';
                    final locName = loc['name']?.toString() ?? '';
                    final isSelected = _activeBranches.contains(locId);
                    return PopupMenuItem<String>(
                      value: locId,
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Icons.check_box : Icons.check_box_outline_blank,
                            color: isSelected ? const Color(0xFF00626A) : Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Text(locName),
                        ],
                      ),
                    );
                  }).toList();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBranchStockAllocationCard() {
    final initialStockVal = int.tryParse(_initialStockController.text) ?? 0;
    final totalAllocated = _calculateTotalAllocated();
    final isMatching = totalAllocated == initialStockVal;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16, bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BRANCH STOCK ALLOCATION',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF374151),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          ..._activeBranches.map((locId) {
            final loc = widget.locations.firstWhere(
              (l) => l['id']?.toString() == locId,
              orElse: () => {'name': 'Unknown'},
            );
            final locName = loc['name']?.toString() ?? 'Unknown';
            final controller = _branchStocks[locId] ??= TextEditingController(text: '0');

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      locName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    height: 36,
                    child: TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          const Divider(height: 24, color: Color(0xFFE5E7EB)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Allocated:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF374151),
                ),
              ),
              Text(
                '$totalAllocated / $initialStockVal',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isMatching ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleSubmit() async {
    if (_nameController.text.isEmpty || _priceController.text.isEmpty || _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product title, price and category are required')),
      );
      return;
    }

    if (_activeBranches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one active branch is required')),
      );
      return;
    }

    final initialStockVal = int.tryParse(_initialStockController.text) ?? 0;
    final totalAllocated = _calculateTotalAllocated();
    if (totalAllocated != initialStockVal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Total allocated stock ($totalAllocated) must match Initial Stock Level ($initialStockVal)')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final grossStr = _grossWeightController.text.replaceAll(RegExp(r'[^\d.]'), '');
      final netStr = _netWeightController.text.replaceAll(RegExp(r'[^\d.]'), '');
      
      final grossVal = (double.tryParse(grossStr) ?? 1.0);
      final netVal = (double.tryParse(netStr) ?? 1.0);

      final grossGrams = grossVal < 20 ? (grossVal * 1000).toInt() : grossVal.toInt();
      final netGrams = netVal < 20 ? (netVal * 1000).toInt() : netVal.toInt();

      final brandId = _selectedBrandId ?? (widget.brands.isNotEmpty ? widget.brands.first['id']?.toString() : null);

      if (brandId == null) {
        throw Exception('Please select a Brand');
      }

      final Map<String, int> branchStocksMap = {};
      for (var locId in _activeBranches) {
        branchStocksMap[locId] = int.tryParse(_branchStocks[locId]?.text ?? '0') ?? 0;
      }

      final success = await widget.onSubmitProduct(
        name: _nameController.text,
        categoryId: _selectedCategoryId!,
        brandId: brandId,
        price: double.tryParse(_priceController.text) ?? 0.0,
        basePrice: double.tryParse(_basePriceController.text) ?? 0.0,
        grossWeight: grossGrams,
        netWeight: netGrams,
        gstApplicable: _selectedGstPercent > 0,
        gstPercent: _selectedGstPercent,
        locationIds: _activeBranches.toList(),
        branchStocks: branchStocksMap,
        localImagePath: _imageFile?.path,
      );

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });

      if (success) {
        _nameController.clear();
        _grossWeightController.clear();
        _netWeightController.clear();
        _priceController.clear();
        _basePriceController.clear();
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product submitted for admin review')),
        );
        widget.onBack();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit product: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Add New Fresh Goods Item',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: widget.onBack,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Title
            _buildFieldLabel('Product Title'),
            TextField(
              controller: _nameController,
              decoration: _getInputDecoration(hintText: 'e.g. Karimeen (Pearl Spot)'),
            ),

            // Product Image
            _buildFieldLabel('Product Image'),
            Row(
              children: [
                ElevatedButton(
                  onPressed: _pickImage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF3F4F6),
                    foregroundColor: Colors.black87,
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFFE5E7EB)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: const Text('Choose file', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _imageFile != null ? _imageFile!.path.split('/').last : 'No file chosen',
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (_imageFile != null) ...[
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                padding: const EdgeInsets.all(4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.file(
                    _imageFile!,
                    height: 120,
                    width: 120,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],

            // Product Brand
            _buildFieldLabel('Product Brand'),
            ButtonTheme(
              alignedDropdown: true,
              child: DropdownButtonFormField<String>(
                value: _selectedBrandId,
                isExpanded: true,
                decoration: _getInputDecoration(hintText: 'Select Brand'),
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(6),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                items: widget.brands.isEmpty
                    ? [const DropdownMenuItem(value: 'new-brand', child: Text('New Brand'))]
                    : widget.brands.map((brand) {
                        return DropdownMenuItem<String>(
                          value: brand['id']?.toString(),
                          child: Text(brand['name']?.toString() ?? ''),
                        );
                      }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedBrandId = val;
                    // Reset selected category to the first matching category under this brand
                    final matchedCats = widget.categories.where((cat) => cat['brandId']?.toString() == val).toList();
                    if (matchedCats.isNotEmpty) {
                      _selectedCategoryId = matchedCats.first['id']?.toString();
                    } else {
                      _selectedCategoryId = null;
                    }
                  });
                },
              ),
            ),

            // Directory Category
            _buildFieldLabel('Directory Category'),
            ButtonTheme(
              alignedDropdown: true,
              child: DropdownButtonFormField<String>(
                value: _selectedCategoryId,
                isExpanded: true,
                decoration: _getInputDecoration(hintText: 'Select Category'),
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(6),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                items: widget.categories
                    .where((cat) => cat['brandId']?.toString() == _selectedBrandId)
                    .map((cat) {
                  return DropdownMenuItem<String>(
                    value: cat['id']?.toString(),
                    child: Text(cat['name']?.toString() ?? ''),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() => _selectedCategoryId = val);
                },
              ),
            ),

            // Gross Weight & Net Weight Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Gross Weight'),
                      TextField(
                        controller: _grossWeightController,
                        decoration: _getInputDecoration(hintText: 'e.g. 500g'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Net Weight'),
                      TextField(
                        controller: _netWeightController,
                        decoration: _getInputDecoration(hintText: 'e.g. 450g'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Retail Price & Unit Cost Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Retail Selling Price (₹ unit)'),
                      TextField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: _getInputDecoration(hintText: 'e.g. 320'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Unit Cost / Purchase Price (₹)'),
                      TextField(
                        controller: _basePriceController,
                        keyboardType: TextInputType.number,
                        decoration: _getInputDecoration(hintText: 'e.g. 280'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // GST Percentage Dropdown
            _buildFieldLabel('GST Percentage'),
            ButtonTheme(
              alignedDropdown: true,
              child: DropdownButtonFormField<int>(
                value: _selectedGstPercent,
                isExpanded: true,
                decoration: _getInputDecoration(hintText: 'GST Percent'),
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(6),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                items: const [
                  DropdownMenuItem<int>(value: 0, child: Text('GST Exempt (0%)')),
                  DropdownMenuItem<int>(value: 5, child: Text('GST 5%')),
                  DropdownMenuItem<int>(value: 12, child: Text('GST 12%')),
                  DropdownMenuItem<int>(value: 18, child: Text('GST 18%')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedGstPercent = val);
                },
              ),
            ),

            // Initial Stock Level
            _buildFieldLabel('Initial Stock Level'),
            TextField(
              controller: _initialStockController,
              keyboardType: TextInputType.number,
              decoration: _getInputDecoration(hintText: '10'),
            ),

            // Active Branches multi-select
            _buildActiveBranchesField(),

            // BRANCH STOCK ALLOCATION
            _buildBranchStockAllocationCard(),

            const SizedBox(height: 16),

            // Discard & Add Product buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: widget.onBack,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    side: const BorderSide(color: Color(0xFFD1D5DB)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: const Text('Discard', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007A87),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Add Product', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
