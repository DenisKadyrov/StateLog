import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/charts/presentation/charts_screen.dart';
import '../features/daily/presentation/day_entry_screen.dart';
import '../features/events/presentation/event_screen.dart';
import '../features/parameters/presentation/parameter_settings_screen.dart';
import '../features/reports/presentation/report_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/timeline/presentation/timeline_screen.dart';
import '../features/today/presentation/today_screen.dart';
import '../shared/widgets/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) =>
                _fadePage(state, const TodayScreen()),
          ),
          GoRoute(
            path: '/event',
            pageBuilder: (context, state) =>
                _fadePage(state, const EventScreen()),
          ),
          GoRoute(
            path: '/day/:date',
            pageBuilder: (context, state) {
              final date =
                  DateTime.tryParse(state.pathParameters['date'] ?? '');
              return _fadePage(
                state,
                DayEntryScreen(date: date ?? DateTime.now()),
              );
            },
          ),
          GoRoute(
            path: '/timeline',
            pageBuilder: (context, state) =>
                _fadePage(state, const TimelineScreen()),
          ),
          GoRoute(
            path: '/charts',
            pageBuilder: (context, state) =>
                _fadePage(state, const ChartsScreen()),
          ),
          GoRoute(
            path: '/report',
            pageBuilder: (context, state) =>
                _fadePage(state, const ReportScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                _fadePage(state, const SettingsScreen()),
          ),
          GoRoute(
            path: '/settings/parameters',
            pageBuilder: (context, state) =>
                _fadePage(state, const ParameterSettingsScreen()),
          ),
        ],
      ),
    ],
  );
});

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}
