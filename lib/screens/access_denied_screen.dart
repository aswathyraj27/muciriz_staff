import 'package:flutter/material.dart';

class AccessDeniedScreen extends StatelessWidget {
  final VoidCallback onGoBack;

  const AccessDeniedScreen({Key? key, required this.onGoBack}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.gavel, size: 48, color: Colors.red.shade900),
              ),
              const SizedBox(height: 24),
              const Text(
                '403 - Permission Denied',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your staff account does not have sufficient role permissions to access this administrative view. Please contact your manager to update your permission matrix.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF3E494A)),
              ),
              const SizedBox(height: 32),
              OutlinedButton.icon(
                onPressed: onGoBack,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Return to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
