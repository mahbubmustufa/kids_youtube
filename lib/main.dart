// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/main_screen.dart';

void main() => runApp(
  const ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MainScreen(),
    ),
  ),
);
