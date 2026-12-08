import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_strings.dart';

/// Indikator loading terpusat dengan pesan opsional.
class AppLoadingState extends StatelessWidget {
  const AppLoadingState({super.key, this.message = AppStrings.loading});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(message, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
