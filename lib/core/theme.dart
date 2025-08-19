import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.system);
final seedColorProvider = StateProvider<Color>((_) => Colors.indigo);

final kSeedPalette = <Color>[
  Colors.indigo,
  Colors.blue,
  Colors.cyan,
  Colors.teal,
  Colors.green,
  Colors.amber,
  Colors.orange,
  Colors.deepOrange,
  Colors.pink,
  Colors.purple,
];

ThemeData buildLight(Color seed) => ThemeData(
      useMaterial3: true,
      colorScheme:
          ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
    );

ThemeData buildDark(Color seed) => ThemeData(
      useMaterial3: true,
      colorScheme:
          ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
    );
