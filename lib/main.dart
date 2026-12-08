import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'features/inventory/presentation/providers/inventory_provider.dart';
import 'features/inventory/presentation/screens/inventory_screen.dart';
import 'features/scan/presentation/providers/scan_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartFridgeApp());
}

class SmartFridgeApp extends StatelessWidget {
  const SmartFridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => InventoryProvider()),
        ChangeNotifierProvider(create: (_) => ScanProvider()),
      ],
      child: MaterialApp(
        title: 'Smart Fridge',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple,
            brightness: Brightness.light,
          ),
        ),
        home: const InventoryScreen(),
      ),
    );
  }
}
