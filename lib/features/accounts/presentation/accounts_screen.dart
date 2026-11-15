import 'package:flutter/material.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản và Ví')),
      body: const Center(
        child: Text('Màn hình Tài khoản và Ví (Sẽ hoàn thiện ở Giai đoạn 3)'),
      ),
    );
  }
}
