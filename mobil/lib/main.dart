import 'package:flutter/material.dart';

import 'navigasyon_ekrani.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff1767d9)),
        scaffoldBackgroundColor: const Color(0xfff7f9fc),
      ),
      home: const NavigasyonEkrani(),
    ),
  );
}
