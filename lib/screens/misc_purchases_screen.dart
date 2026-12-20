import 'package:flutter/material.dart';
import '../models/misc_purchase.dart';
import '../services/api_service.dart';

class MiscPurchasesScreen extends StatefulWidget {
  final List<MiscPurchaseModel> purchases;
  final List<Map<String, dynamic>> locations;
  final ApiService apiService;
  final VoidCallback onBack;
  final String? activeLocationId;
  final Future<bool> Function({
    required String item,
    required String qty,
    required double cost,
    required String notes,
    required String locationId,
  }) onAddPurchase;

  const MiscPurchasesScreen({
    Key? key,
    required this.purchases,
    required this.locations,
    required this.apiService,
    required this.onBack,
    required this.onAddPurchase,
    this.activeLocationId,
  }) : super(key: key);

  @override
  State<MiscPurchasesScreen> createState() => _MiscPurchasesScreenState();
}

class _MiscPurchasesScreenState extends State<MiscPurchasesScreen> {
  final _itemController = TextEditingController();
  final _qtyController = TextEditingController();
  final _costController = TextEditingController();
  final _notesController = TextEditingController();
  
  String? _selectedLocationId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedLocationId = widget.activeLocationId ??
        (widget.locations.isNotEmpty ? widget.locations.first['id']?.toString() : null);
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

  Future<void> _submitFromDialog(BuildContext dialogContext, StateSetter setStateDialog) async {
    final itemText = _itemController.text.trim();
    final qtyText = _qtyController.text.trim();
    final costText = _costController.text.trim();

    if (itemText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the expenditure description')),
      );
      return;
    }

    if (qtyText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the quantity')),
      );
      return;
    }

    if (costText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the cost')),
      );
      return;
    }

    final digitsRegExp = RegExp(r'^\d+');
    final match = digitsRegExp.firstMatch(qtyText);
    int parsedQty = 1;
    if (match != null) {
      parsedQty = int.tryParse(match.group(0)!) ?? 1;
    } else {
      final anyDigitRegExp = RegExp(r'\d+');
      final anyMatch = anyDigitRegExp.firstMatch(qtyText);
      if (anyMatch != null) {
        parsedQty = int.tryParse(anyMatch.group(0)!) ?? 1;
      }
    }

    final costVal = double.tryParse(costText);
    if (costVal == null || costVal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cost must be a positive number')),
      );
      return;
    }

    if (_selectedLocationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a location')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });
    setStateDialog(() {});

    try {
      final fullNotes = "Quantity / Lot size: $qtyText\n"
          "${_notesController.text.trim()}";

      final success = await widget.onAddPurchase(
        item: itemText,
        qty: parsedQty.toString(),
        cost: costVal,
        notes: fullNotes,
        locationId: _selectedLocationId!,
      );

      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });

      if (success) {
        _itemController.clear();
        _qtyController.clear();
        _costController.clear();
        _notesController.clear();

        if (dialogContext.mounted) {
          Navigator.of(dialogContext).pop();
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      setStateDialog(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save purchase: $e')),
      );
    }
  }

  void _openAddModal() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Record Store Expense',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      _buildFieldLabel('Expenditure Description'),
                      TextField(
                        controller: _itemController,
                        decoration: _getInputDecoration(hintText: 'e.g. Ice packing bags for fish delivery'),
                      ),
                      
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel('Quantity / Lot size'),
                                TextField(
                                  controller: _qtyController,
                                  decoration: _getInputDecoration(hintText: 'e.g. 100 nos, 1 month'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel('Expense Cost (₹)'),
                                TextField(
                                  controller: _costController,
                                  keyboardType: TextInputType.number,
                                  decoration: _getInputDecoration(hintText: 'e.g. 450'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      
                      _buildFieldLabel('Store Unit Location'),
                      ButtonTheme(
                        alignedDropdown: true,
                        child: DropdownButtonFormField<String>(
                          value: _selectedLocationId,
                          isExpanded: true,
                          decoration: _getInputDecoration(hintText: 'Select Location'),
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                          items: widget.locations.map((loc) {
                            return DropdownMenuItem<String>(
                              value: loc['id']?.toString(),
                              child: Text(loc['name']?.toString() ?? ''),
                            );
                          }).toList(),
                          onChanged: null,
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              _itemController.clear();
                              _qtyController.clear();
                              _costController.clear();
                              _notesController.clear();
                              Navigator.of(context).pop();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            child: const Text('Cancel', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w500)),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: _isSaving ? null : () async {
                              await _submitFromDialog(context, setStateDialog);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF007A87),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('Record Expense', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: const Text('Misc Purchases Log'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: widget.purchases.length,
        itemBuilder: (context, index) {
          final p = widget.purchases[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFDDFBFF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.receipt, color: Color(0xFF00626A)),
              ),
              title: Text(p.item, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${p.qty} • ${p.date}\nNotes: ${p.notes}'),
              isThreeLine: true,
              trailing: Text(
                '₹${p.cost.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF00626A),
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddModal,
        backgroundColor: const Color(0xFF0E7C86),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
