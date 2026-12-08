/// Entitas sesi pembayaran QRIS Simulasi pada `payment_sessions`.
class PaymentSessionEntity {
  const PaymentSessionEntity({
    required this.id,
    this.transactionId,
    required this.referenceCode,
    required this.nonce,
    required this.qrPayload,
    required this.amount,
    required this.status,
    required this.isSimulation,
    this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? transactionId;
  final String referenceCode;
  final String nonce;
  final String qrPayload;
  final int amount;
  final String status;
  final bool isSimulation;
  final String? expiresAt;
  final String createdAt;
  final String updatedAt;

  factory PaymentSessionEntity.fromMap(Map<String, Object?> map) {
    return PaymentSessionEntity(
      id: map['id'] as String,
      transactionId: map['transaction_id'] as String?,
      referenceCode: map['reference_code'] as String,
      nonce: map['nonce'] as String,
      qrPayload: map['qr_payload'] as String,
      amount: (map['amount'] as int?) ?? 0,
      status: map['status'] as String,
      isSimulation: ((map['is_simulation'] as int?) ?? 1) == 1,
      expiresAt: map['expires_at'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}
