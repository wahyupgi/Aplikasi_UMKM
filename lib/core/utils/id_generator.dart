import 'dart:math';

import 'package:uuid/uuid.dart';

/// Generator UUID v4, nonce kriptografis, dan nomor referensi transaksi.
abstract final class IdGenerator {
  static const Uuid _uuid = Uuid();
  static final Random _secureRandom = Random.secure();

  /// Menghasilkan UUID v4 baru.
  static String newUuid() => _uuid.v4();

  /// Menghasilkan nonce heksadesimal acak untuk sesi QRIS simulasi.
  static String newNonce({int length = 12}) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List<String>.generate(
      length,
      (_) => chars[_secureRandom.nextInt(chars.length)],
    ).join();
  }

  /// Format nomor transaksi: `TRX-YYYYMMDD-XXXX` (atau `SIM-YYYYMMDD-XXXX`).
  static String formatTransactionNumber({
    required DateTime date,
    required int sequence,
    bool isSimulation = false,
  }) {
    final prefix = isSimulation ? 'SIM' : 'TRX';
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final seq = sequence.toString().padLeft(4, '0');
    return '$prefix-$y$m$d-$seq';
  }

  /// Format nomor pembelian bahan baku: `PO-YYYYMMDD-XXXX`.
  static String formatPurchaseNumber({
    required DateTime date,
    required int sequence,
  }) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final seq = sequence.toString().padLeft(4, '0');
    return 'PO-$y$m$d-$seq';
  }
}
