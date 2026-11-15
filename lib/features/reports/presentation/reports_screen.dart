import 'package:flutter/material.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo')),
      body: const Center(
        child: Text(
          'Màn hình Báo cáo & Thống kê (Sẽ hoàn thiện ở Giai đoạn 6)',
        ),
      ),
    );
  }
}
