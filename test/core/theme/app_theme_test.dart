// Primary page-background architecture regression tests.
//
// The app background must stay AppColors.loginBackground (#496791) across
// every screen: pages inherit it from the theme defaults, and dark colors
// survive only on intentional components (cards, fields, dialogs, gauges).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/theme/app_theme.dart';

void main() {
  group('primary page background', () {
    test('scaffold default is the primary blue, not ink', () {
      final theme = buildMainStndTheme();
      expect(theme.scaffoldBackgroundColor, AppColors.loginBackground);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF496791));
    });

    test('app bar default is the primary blue, not ink', () {
      final theme = buildMainStndTheme();
      expect(theme.appBarTheme.backgroundColor, AppColors.loginBackground);
    });

    test('ink is preserved for components, not redefined', () {
      // The dark ink token must keep existing: it still backs text on
      // amber, icon foregrounds, and gauge faces.
      expect(AppColors.ink, const Color(0xFF192230));
      expect(AppColors.loginBackground, const Color(0xFF496791));
      expect(AppColors.loginBackground, isNot(AppColors.ink));
    });

    test('dark component surfaces are preserved', () {
      final theme = buildMainStndTheme();
      expect(theme.cardTheme.color, AppColors.coal);
      expect(theme.dialogTheme.backgroundColor, AppColors.coal);
      expect(theme.colorScheme.surface, AppColors.coal);
    });
  });
}
