import 'package:flutter/material.dart';

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ngân sách')),
      body: const Center(
        child: Text('Màn hình Ngân sách (Sẽ hoàn thiện ở Giai đoạn 5)'),
      ),
    );
  }
}
