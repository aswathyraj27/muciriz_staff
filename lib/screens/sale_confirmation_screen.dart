import 'package:flutter/material.dart';

class SaleConfirmationScreen extends StatefulWidget {
  final double subtotal;
  final VoidCallback onBackToOrders;
  final Future<bool> Function(String paymentMode) onConfirmSale;

  const SaleConfirmationScreen({
    Key? key,
    required this.subtotal,
    required this.onBackToOrders,
    required this.onConfirmSale,
  }) : super(key: key);

  @override
  State<SaleConfirmationScreen> createState() => _SaleConfirmationScreenState();
}

class _SaleConfirmationScreenState extends State<SaleConfirmationScreen> {
  String _paymentMode = 'UPI';
  bool _printReceipt = true;
  bool _isProcessing = false;
  bool _isCompleted = false;

  double get _total => widget.subtotal;

  void _handleConfirmSale() async {
    setState(() => _isProcessing = true);
    try {
      final success = await widget.onConfirmSale(_paymentMode);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        if (success) {
          _isCompleted = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to complete sale: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCompleted) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDDFBFF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    size: 56,
                    color: Color(0xFF00626A),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Sale Completed!',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00626A),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Paid ₹${_total.toStringAsFixed(0)} via $_paymentMode',
                  style: const TextStyle(fontSize: 16, color: Color(0xFF3E494A)),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: widget.onBackToOrders,
                  child: const Text('Back to Orders List'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sale Confirmation'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row('Subtotal', '₹${_total.toStringAsFixed(2)}'),
                    const Divider(height: 20),
                    _row('Grand Total', '₹${_total.toStringAsFixed(2)}', isBold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'SELECT PAYMENT MODE',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: Color(0xFF3E494A),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: ['UPI', 'Cash'].map((mode) {
                final isSelected = _paymentMode == mode;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: OutlinedButton(
                      onPressed: () => setState(() => _paymentMode = mode),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: isSelected ? const Color(0xFF00626A) : Colors.white,
                        foregroundColor: isSelected ? Colors.white : const Color(0xFF0B1C30),
                        side: BorderSide(
                          color: isSelected ? const Color(0xFF00626A) : const Color(0xFFBDC9CA),
                        ),
                      ),
                      child: Text(mode),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _handleConfirmSale,
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text('Complete Sale (₹${_total.toStringAsFixed(2)})'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool isBold = false, bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isDiscount ? const Color(0xFF16A34A) : const Color(0xFF3E494A),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isDiscount ? const Color(0xFF16A34A) : (isBold ? const Color(0xFF00626A) : const Color(0xFF1a1c1c)),
          ),
        ),
      ],
    );
  }
}
