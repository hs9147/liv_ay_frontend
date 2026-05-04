import 'package:flutter/material.dart';

class StoreScreen extends StatelessWidget {
  const StoreScreen({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text('상점'), backgroundColor: Colors.black), body: const Center(child: Text("인앱 결제 및 보상형 광고 연동 위치", style: TextStyle(color: Colors.white))));
  }
}