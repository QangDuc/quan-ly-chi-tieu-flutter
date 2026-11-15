import 'package:flutter/material.dart';

class TransactionFormScreen extends StatelessWidget {
  const TransactionFormScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm giao dịch')),
      body: const Center(
        child: Text(
          'Màn hình Thêm/Sửa giao dịch (Sẽ hoàn thiện ở Giai đoạn 4)',
        ),
      ),
    );
  }
}
