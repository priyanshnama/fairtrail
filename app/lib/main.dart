import 'package:flutter/material.dart';

void main() => runApp(const FairtrailApp());

class FairtrailApp extends StatelessWidget {
  const FairtrailApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fairtrail',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F4C4A)),
        useMaterial3: true,
      ),
      home: const Scaffold(),
    );
  }
}
