import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeContent extends StatelessWidget {
  const HomeContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Welcome to MyHealthNumbers', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.push('/ocr'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Text('Start OCR Scan'),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => context.push('/dashboard'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Text('Open Dashboard'),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => context.push('/reports'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Text('View Reports'),
            ),
          ),
        ],
      ),
    );
  }
}
