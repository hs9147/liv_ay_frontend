import 'package:flutter/material.dart';
import 'main_navigation.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("Liv_ay", style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.purpleAccent)),
              const SizedBox(height: 60),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
                onPressed: () async {
                  // TODO: Firebase 구글 로그인 연동 후 
                  // await apiClient.registerUser("뉴비");
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
                },
                child: const Text("Google 계정으로 시작", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ),
    );
  }
}

