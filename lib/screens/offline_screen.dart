import 'package:flutter/material.dart';

class OfflineScreen extends StatelessWidget {
  final VoidCallback onRetryConnection;

  const OfflineScreen({Key? key, required this.onRetryConnection}) : super(key: key);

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
                  color: Colors.amber.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.wifi_off, size: 48, color: Colors.amber.shade900),
              ),
              const SizedBox(height: 24),
              const Text(
                'No Internet Connection',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'You are currently in offline mode. Orders and POS sales will be saved locally in SQLite and synchronized when network connectivity is restored.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF3E494A)),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: onRetryConnection,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry Connection'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
