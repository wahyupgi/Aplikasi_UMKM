import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_formatter.dart';
import 'database_provider.dart';

/// Mengelola mode tema (Sistem / Terang / Gelap) dan menyimpannya ke SQLite.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    Future<void>.microtask(_loadThemeMode);
    return ThemeMode.system;
  }

  Future<void> _loadThemeMode() async {
    final appDb = ref.read(appDatabaseProvider);
    final raw = await appDb.getSetting(SettingKeys.themeMode);
    if (!ref.mounted) return;
    state = _fromString(raw);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final appDb = ref.read(appDatabaseProvider);
    await appDb.setSetting(
      SettingKeys.themeMode,
      _toString(mode),
      updatedAtIso: DateFormatter.nowIsoUtc(),
    );
  }

  static ThemeMode _fromString(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _toString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
