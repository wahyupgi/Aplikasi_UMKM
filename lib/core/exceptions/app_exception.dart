/// Hierarki exception terstruktur untuk lapisan domain, data, dan keamanan.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.cause});
}

final class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause});
}

final class InsufficientStockException extends AppException {
  const InsufficientStockException(super.message, {super.cause});
}

final class DuplicateTransactionException extends AppException {
  const DuplicateTransactionException(super.message, {super.cause});
}

final class SecurityException extends AppException {
  const SecurityException(super.message, {super.cause});
}

final class BackupException extends AppException {
  const BackupException(super.message, {super.cause});
}
