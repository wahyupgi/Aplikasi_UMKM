import '../../../cashier/domain/entities/cart_models.dart';

/// Header transaksi pada tabel `transactions`.
class TransactionEntity {
  const TransactionEntity({
    required this.id,
    required this.transactionNumber,
    required this.idempotencyKey,
    required this.businessDate,
    this.customerName,
    this.tableNumber,
    this.orderNotes,
    required this.subtotal,
    required this.discountType,
    required this.discountValue,
    required this.discountAmount,
    required this.netSales,
    required this.taxEnabled,
    required this.taxLabel,
    required this.taxRateBps,
    required this.taxAmount,
    required this.grandTotal,
    required this.totalHpp,
    required this.grossProfit,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.isSimulation,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String transactionNumber;
  final String idempotencyKey;
  final String businessDate;
  final String? customerName;
  final String? tableNumber;
  final String? orderNotes;
  final int subtotal;
  final DiscountType discountType;
  final int discountValue;
  final int discountAmount;
  final int netSales;
  final bool taxEnabled;
  final String taxLabel;
  final int taxRateBps;
  final int taxAmount;
  final int grandTotal;
  final int totalHpp;
  final int grossProfit;
  final String paymentMethod;
  final String paymentStatus;
  final bool isSimulation;
  final String createdAt;
  final String updatedAt;

  String get taxDisplayLabel {
    final percent = taxRateBps / 100.0;
    final percentStr = percent == percent.roundToDouble()
        ? '${percent.round()}%'
        : '${percent.toStringAsFixed(1)}%';
    return '$taxLabel $percentStr';
  }

  factory TransactionEntity.fromMap(Map<String, Object?> map) {
    return TransactionEntity(
      id: map['id'] as String,
      transactionNumber: map['transaction_number'] as String,
      idempotencyKey: map['idempotency_key'] as String,
      businessDate: map['business_date'] as String,
      customerName: map['customer_name'] as String?,
      tableNumber: map['table_number'] as String?,
      orderNotes: map['order_notes'] as String?,
      subtotal: (map['subtotal'] as int?) ?? 0,
      discountType: DiscountType.fromDb(map['discount_type'] as String?),
      discountValue: (map['discount_value'] as int?) ?? 0,
      discountAmount: (map['discount_amount'] as int?) ?? 0,
      netSales: (map['net_sales'] as int?) ?? 0,
      taxEnabled: ((map['tax_enabled'] as int?) ?? 0) == 1,
      taxLabel: (map['tax_label'] as String?) ?? 'Pajak',
      taxRateBps: (map['tax_rate_bps'] as int?) ?? 0,
      taxAmount: (map['tax_amount'] as int?) ?? 0,
      grandTotal: (map['grand_total'] as int?) ?? 0,
      totalHpp: (map['total_hpp'] as int?) ?? 0,
      grossProfit: (map['gross_profit'] as int?) ?? 0,
      paymentMethod: map['payment_method'] as String,
      paymentStatus: map['payment_status'] as String,
      isSimulation: ((map['is_simulation'] as int?) ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

/// Snapshot baris item pada `transaction_items`.
class TransactionItemEntity {
  const TransactionItemEntity({
    required this.id,
    required this.transactionId,
    this.productId,
    required this.productNameSnapshot,
    required this.unitSnapshot,
    required this.stockModeSnapshot,
    required this.sellingPriceSnapshot,
    required this.hppSnapshot,
    required this.quantity,
    required this.lineSubtotal,
    required this.lineHpp,
    required this.createdAt,
  });

  final String id;
  final String transactionId;
  final String? productId;
  final String productNameSnapshot;
  final String unitSnapshot;
  final String stockModeSnapshot;
  final int sellingPriceSnapshot;
  final int hppSnapshot;
  final int quantity;
  final int lineSubtotal;
  final int lineHpp;
  final String createdAt;

  factory TransactionItemEntity.fromMap(Map<String, Object?> map) {
    return TransactionItemEntity(
      id: map['id'] as String,
      transactionId: map['transaction_id'] as String,
      productId: map['product_id'] as String?,
      productNameSnapshot: map['product_name_snapshot'] as String,
      unitSnapshot: map['unit_snapshot'] as String,
      stockModeSnapshot: map['stock_mode_snapshot'] as String,
      sellingPriceSnapshot: (map['selling_price_snapshot'] as int?) ?? 0,
      hppSnapshot: (map['hpp_snapshot'] as int?) ?? 0,
      quantity: (map['quantity'] as int?) ?? 0,
      lineSubtotal: (map['line_subtotal'] as int?) ?? 0,
      lineHpp: (map['line_hpp'] as int?) ?? 0,
      createdAt: map['created_at'] as String,
    );
  }
}

/// Data pembayaran pada `payments`.
class PaymentEntity {
  const PaymentEntity({
    required this.id,
    required this.transactionId,
    required this.paymentMethod,
    required this.status,
    required this.amountDue,
    required this.amountReceived,
    required this.changeAmount,
    required this.isSimulation,
    this.paidAt,
    required this.createdAt,
  });

  final String id;
  final String transactionId;
  final String paymentMethod;
  final String status;
  final int amountDue;
  final int amountReceived;
  final int changeAmount;
  final bool isSimulation;
  final String? paidAt;
  final String createdAt;

  factory PaymentEntity.fromMap(Map<String, Object?> map) {
    return PaymentEntity(
      id: map['id'] as String,
      transactionId: map['transaction_id'] as String,
      paymentMethod: map['payment_method'] as String,
      status: map['status'] as String,
      amountDue: (map['amount_due'] as int?) ?? 0,
      amountReceived: (map['amount_received'] as int?) ?? 0,
      changeAmount: (map['change_amount'] as int?) ?? 0,
      isSimulation: ((map['is_simulation'] as int?) ?? 0) == 1,
      paidAt: map['paid_at'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}

/// Catatan void atau retur pada `transaction_reversals`.
class TransactionReversalEntity {
  const TransactionReversalEntity({
    required this.id,
    required this.transactionId,
    required this.reversalType,
    required this.reason,
    required this.reversedAmount,
    required this.reversedHpp,
    required this.isSimulation,
    required this.createdAt,
  });

  final String id;
  final String transactionId;
  final String reversalType;
  final String reason;
  final int reversedAmount;
  final int reversedHpp;
  final bool isSimulation;
  final String createdAt;

  factory TransactionReversalEntity.fromMap(Map<String, Object?> map) {
    return TransactionReversalEntity(
      id: map['id'] as String,
      transactionId: map['transaction_id'] as String,
      reversalType: map['reversal_type'] as String,
      reason: map['reason'] as String,
      reversedAmount: (map['reversed_amount'] as int?) ?? 0,
      reversedHpp: (map['reversed_hpp'] as int?) ?? 0,
      isSimulation: ((map['is_simulation'] as int?) ?? 0) == 1,
      createdAt: map['created_at'] as String,
    );
  }
}

/// Agregat lengkap transaksi untuk halaman detail & struk digital.
class TransactionDetailEntity {
  const TransactionDetailEntity({
    required this.transaction,
    required this.items,
    this.payment,
    this.reversal,
  });

  final TransactionEntity transaction;
  final List<TransactionItemEntity> items;
  final PaymentEntity? payment;
  final TransactionReversalEntity? reversal;
}

class CheckoutItemInput {
  const CheckoutItemInput({required this.productId, required this.quantity});

  final String productId;
  final int quantity;
}

class CheckoutRequest {
  const CheckoutRequest({
    required this.idempotencyKey,
    required this.items,
    required this.discountType,
    required this.discountValue,
    required this.taxEnabled,
    required this.taxLabel,
    required this.taxRateBps,
    required this.paymentMethod,
    required this.amountReceived,
    required this.isSimulation,
    this.customerName,
    this.tableNumber,
    this.orderNotes,
    this.paymentSessionId,
  });

  final String idempotencyKey;
  final List<CheckoutItemInput> items;
  final DiscountType discountType;
  final int discountValue;
  final bool taxEnabled;
  final String taxLabel;
  final int taxRateBps;
  final String paymentMethod;
  final int amountReceived;
  final bool isSimulation;
  final String? customerName;
  final String? tableNumber;
  final String? orderNotes;
  final String? paymentSessionId;
}

enum SimulationFilter { all, realOnly, simulationOnly }

class TransactionFilter {
  const TransactionFilter({
    this.searchQuery = '',
    this.dateFrom,
    this.dateTo,
    this.paymentMethod,
    this.paymentStatus,
    this.simulationFilter = SimulationFilter.all,
  });

  final String searchQuery;
  final String? dateFrom;
  final String? dateTo;
  final String? paymentMethod;
  final String? paymentStatus;
  final SimulationFilter simulationFilter;

  TransactionFilter copyWith({
    String? searchQuery,
    String? dateFrom,
    bool clearDateFrom = false,
    String? dateTo,
    bool clearDateTo = false,
    String? paymentMethod,
    bool clearPaymentMethod = false,
    String? paymentStatus,
    bool clearPaymentStatus = false,
    SimulationFilter? simulationFilter,
  }) {
    return TransactionFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDateTo ? null : (dateTo ?? this.dateTo),
      paymentMethod: clearPaymentMethod
          ? null
          : (paymentMethod ?? this.paymentMethod),
      paymentStatus: clearPaymentStatus
          ? null
          : (paymentStatus ?? this.paymentStatus),
      simulationFilter: simulationFilter ?? this.simulationFilter,
    );
  }
}
