import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';

/// Profil alt sayfalarının iskeleti: başlık ve geri butonu. Sayfa doğrudan
/// açıldıysa (geri gidilecek sayfa yoksa) geri butonu Profil'e götürür.
class SubpageScaffold extends StatelessWidget {
  const SubpageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
  });

  final String title;
  final Widget body;

  /// Alt kenara sabit içerik (ör. "Kaydet" butonu).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          tooltip: 'Geri',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.profile),
        ),
      ),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: bottom,
    );
  }
}
