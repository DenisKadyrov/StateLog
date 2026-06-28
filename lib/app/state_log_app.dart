import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/security/security_gate.dart';
import '../features/parameters/presentation/parameter_setup_gate.dart';
import 'app_router.dart';
import 'app_theme.dart';

class StateLogApp extends ConsumerWidget {
  const StateLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'StateLog',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      routerConfig: router,
      builder: (context, child) => SecurityGate(
        child: ParameterSetupGate(child: child ?? const SizedBox()),
      ),
    );
  }
}
