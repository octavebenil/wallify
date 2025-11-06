import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/generate_screen.dart';
import 'screens/editor_screen.dart';

final GoRouter appRouter = GoRouter(
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      name: 'generate',
      builder: (BuildContext context, GoRouterState state) => const GenerateScreen(),
    ),
    GoRoute(
      path: '/editor',
      name: 'editor',
      builder: (BuildContext context, GoRouterState state) {
        final args = state.extra as EditorArgs?;
        return EditorScreen(args: args ?? const EditorArgs());
      },
    ),
  ],
);
