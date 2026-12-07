import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'navegacion/url_estrategia.dart';

void main() {
  configurarUrl();
  runApp(const ProviderScope(child: VetcatAdmin()));
}
