import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_strings.dart';
import 'app_secondary_button.dart';

/// Tampilan keadaan gagal (error state) dengan tombol coba lagi opsional.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    this.title = 'Terjadi Kesalahan',
    this.message = AppStrings.errorDefaultMessage,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorColor = theme.colorScheme.error;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: errorColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline, size: 36, color: errorColor),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 16),
              AppSecondaryButton(
                label: AppStrings.retry,
                icon: Icons.refresh,
                onPressed: onRetry,
                fullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
