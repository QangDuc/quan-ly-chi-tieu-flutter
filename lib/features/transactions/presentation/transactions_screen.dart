import 'package:flutter/material.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Giao dịch')),
      body: const Center(
        child: Text(
          'Màn hình Danh sách giao dịch (Sẽ hoàn thiện ở Giai đoạn 4)',
        ),
      ),
    );
  }
}
