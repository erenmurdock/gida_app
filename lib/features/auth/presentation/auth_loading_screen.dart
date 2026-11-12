import 'package:flutter/material.dart';

/// Oturum açıkken profil (ad) okunurken kısa bekleme ekranı.
class AuthLoadingScreen extends StatelessWidget {
  const AuthLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
