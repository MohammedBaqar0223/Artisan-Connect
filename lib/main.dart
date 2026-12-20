import 'package:flutter/material.dart';
import 'package:artesian/screens/customer/customer_catalog_page.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';

export 'package:artesian/services/product_service.dart';
export 'package:artesian/screens/artisan/pricing_assistant_page.dart';

void main() {
  runApp(const ArtisanApp());
}

class ArtisanApp extends StatefulWidget {
  const ArtisanApp({super.key});

  @override
  State<ArtisanApp> createState() => _ArtisanAppState();
}

class _ArtisanAppState extends State<ArtisanApp> {
  final AppState _appState = AppState();

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: _appState,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'KalaGiri Marketplace',
        theme: AppTheme.light(),
        home: const CustomerCatalogPage(),
      ),
    );
  }
}
