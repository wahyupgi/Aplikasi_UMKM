import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../cashier/domain/entities/cart_models.dart';
import '../../../cashier/domain/services/pos_calculator.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../domain/entities/transaction_entities.dart';

/// Repository transaksi penjualan POS dengan jaminan transaksi SQLite atomik,
/// pencegahan duplikasi, pengurangan stok aman, serta pemisahan aktual & simulasi.
class TransactionRepository {
  TransactionRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  Future<TransactionDetailEntity> checkout(
    CheckoutRequest request, {
    DateTime? now,
  }) async {
    if (request.items.isEmpty) {
      throw const ValidationException('Keranjang belanja tidak boleh kosong');
    }

    final current = now ?? DateTime.now();
    final businessDate = DateFormatter.toIsoDate(current);
    final isoNow = DateFormatter.nowIsoUtc();

    final isSimulation =
        request.isSimulation ||
        request.paymentMethod == AppConstants.paymentMethodQrisSimulation;

    final txnId = IdGenerator.newUuid();

    await _appDatabase.runInTransaction((txn) async {
      // 1. Cegah transaksi ganda menggunakan idempotency_key unik
      final dupRows = await txn.query(
        DatabaseTables.transactions,
        columns: const <String>['id'],
        where: 'idempotency_key = ?',
        whereArgs: <Object?>[request.idempotencyKey],
        limit: 1,
      );
      if (dupRows.isNotEmpty) {
        throw const DuplicateTransactionException(
          'Transaksi ini sudah diproses sebelumnya.',
        );
      }

      // 2. Gabungkan quantity per produk dan muat master produk aktual dari DB
      final qtyByProduct = <String, int>{};
      for (final item in request.items) {
        if (item.quantity <= 0) {
          throw const ValidationException(
            'Quantity produk harus lebih dari nol',
          );
        }
        qtyByProduct[item.productId] =
            (qtyByProduct[item.productId] ?? 0) + item.quantity;
      }

      final cartItems = <CartItem>[];
      for (final entry in qtyByProduct.entries) {
        final productRows = await txn.rawQuery(
          '''
          SELECT p.*, c.name AS category_name
          FROM ${DatabaseTables.products} p
          LEFT JOIN ${DatabaseTables.categories} c ON c.id = p.category_id
          WHERE p.id = ?
          LIMIT 1
        ''',
          <Object?>[entry.key],
        );

        if (productRows.isEmpty) {
          throw const ValidationException('Produk tidak ditemukan');
        }
        final product = ProductEntity.fromMap(productRows.first);
        if (!product.isActive) {
          throw ValidationException('Produk "${product.name}" sedang nonaktif');
        }
        if (!product.isAvailable) {
          throw ValidationException(
            'Produk "${product.name}" sedang tidak tersedia',
          );
        }
        cartItems.add(CartItem(product: product, quantity: entry.value));
      }

      // 3. Validasi stok sebelum penulisan apa pun (hanya untuk mode aktual)
      final recipeRequirementsByIngredient = <String, int>{};
      final ingredientSnapshots = <String, Map<String, Object?>>{};

      if (!isSimulation) {
        for (final item in cartItems) {
          final product = item.product;
          if (product.stockMode == AppConstants.stockModeDirect) {
            final requiredMilli = item.quantity * FixedPointMath.scale;
            if (product.stockQtyMilli < requiredMilli) {
              throw InsufficientStockException(
                'Stok "${product.name}" tidak mencukupi.',
              );
            }
          } else if (product.stockMode == AppConstants.stockModeRecipe) {
            final recipeRows = await txn.query(
              DatabaseTables.productRecipes,
              where: 'product_id = ?',
              whereArgs: <Object?>[product.id],
            );
            for (final recipe in recipeRows) {
              final ingredientId = recipe['ingredient_id'] as String;
              final qtyPerUnitMilli = recipe['quantity_base_milli'] as int;
              final totalNeeded = qtyPerUnitMilli * item.quantity;
              recipeRequirementsByIngredient[ingredientId] =
                  (recipeRequirementsByIngredient[ingredientId] ?? 0) +
                  totalNeeded;
            }
          }
        }

        for (final reqEntry in recipeRequirementsByIngredient.entries) {
          final ingRows = await txn.query(
            DatabaseTables.ingredients,
            where: 'id = ?',
            whereArgs: <Object?>[reqEntry.key],
            limit: 1,
          );
          if (ingRows.isEmpty) {
            throw const ValidationException('Bahan baku resep tidak ditemukan');
          }
          final ing = ingRows.first;
          final availableMilli = (ing['stock_qty_milli'] as int?) ?? 0;
          if (availableMilli < reqEntry.value) {
            throw InsufficientStockException(
              'Stok bahan "${ing['name']}" tidak mencukupi.',
            );
          }
          ingredientSnapshots[reqEntry.key] = ing;
        }
      }

      // 4. Hitung total & laba kotor secara otoritatif
      final calc = PosCalculator.calculate(
        items: cartItems,
        discountType: request.discountType,
        discountValue: request.discountValue,
        taxEnabled: request.taxEnabled,
        taxRateBps: request.taxRateBps,
      );

      final int amountReceived;
      final int changeAmount;
      if (request.paymentMethod == AppConstants.paymentMethodCash) {
        changeAmount = PosCalculator.calculateCashChange(
          grandTotal: calc.grandTotal,
          amountReceived: request.amountReceived,
        );
        amountReceived = request.amountReceived;
      } else if (request.paymentMethod ==
          AppConstants.paymentMethodQrisSimulation) {
        amountReceived = calc.grandTotal;
        changeAmount = 0;
      } else {
        throw const ValidationException('Metode pembayaran tidak valid');
      }

      // 5. Buat nomor transaksi berurutan berdasarkan tanggal & mode
      final countResult = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM ${DatabaseTables.transactions} WHERE business_date = ? AND is_simulation = ?',
        <Object?>[businessDate, isSimulation ? 1 : 0],
      );
      final sequence = ((countResult.first['cnt'] as int?) ?? 0) + 1;
      final txnNumber = IdGenerator.formatTransactionNumber(
        date: current,
        sequence: sequence,
        isSimulation: isSimulation,
      );

      // 6. Simpan header transaksi
      await txn.insert(DatabaseTables.transactions, <String, Object?>{
        'id': txnId,
        'transaction_number': txnNumber,
        'idempotency_key': request.idempotencyKey,
        'business_date': businessDate,
        'customer_name': _nullIfBlank(request.customerName),
        'table_number': _nullIfBlank(request.tableNumber),
        'order_notes': _nullIfBlank(request.orderNotes),
        'subtotal': calc.subtotal,
        'discount_type': request.discountType.dbValue,
        'discount_value': request.discountValue,
        'discount_amount': calc.discountAmount,
        'net_sales': calc.netSales,
        'tax_enabled': request.taxEnabled ? 1 : 0,
        'tax_label': request.taxLabel.trim().isEmpty
            ? AppConstants.defaultTaxLabel
            : request.taxLabel.trim(),
        'tax_rate_bps': request.taxEnabled ? request.taxRateBps : 0,
        'tax_amount': calc.taxAmount,
        'grand_total': calc.grandTotal,
        'total_hpp': calc.totalHpp,
        'gross_profit': calc.grossProfit,
        'payment_method': request.paymentMethod,
        'payment_status': AppConstants.statusPaid,
        'is_simulation': isSimulation ? 1 : 0,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      // 7. Simpan detail item dengan snapshot harga & HPP
      for (final item in cartItems) {
        final product = item.product;
        await txn.insert(DatabaseTables.transactionItems, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'transaction_id': txnId,
          'product_id': product.id,
          'product_name_snapshot': product.name,
          'unit_snapshot': product.unit,
          'stock_mode_snapshot': product.stockMode,
          'selling_price_snapshot': product.sellingPrice,
          'hpp_snapshot': product.hppAmount,
          'quantity': item.quantity,
          'line_subtotal': item.lineSubtotal,
          'line_hpp': item.lineHpp,
          'created_at': isoNow,
        });
      }

      // 8. Simpan catatan pembayaran
      await txn.insert(DatabaseTables.payments, <String, Object?>{
        'id': IdGenerator.newUuid(),
        'transaction_id': txnId,
        'payment_method': request.paymentMethod,
        'status': AppConstants.statusSuccess,
        'amount_due': calc.grandTotal,
        'amount_received': amountReceived,
        'change_amount': changeAmount,
        'is_simulation': isSimulation ? 1 : 0,
        'paid_at': isoNow,
        'created_at': isoNow,
      });

      // 9. Hubungkan sesi QRIS simulasi jika ada
      if (request.paymentSessionId != null) {
        final updatedSessions = await txn.update(
          DatabaseTables.paymentSessions,
          <String, Object?>{
            'transaction_id': txnId,
            'status': AppConstants.statusSuccess,
            'updated_at': isoNow,
          },
          where: 'id = ? AND status = ?',
          whereArgs: <Object?>[
            request.paymentSessionId,
            AppConstants.statusPending,
          ],
        );
        if (updatedSessions == 0) {
          throw const ValidationException(
            'Sesi QRIS simulasi sudah tidak aktif atau telah dibatalkan.',
          );
        }
      }

      // 10. Kurangi stok hanya untuk transaksi aktual (REAL)
      if (!isSimulation) {
        for (final item in cartItems) {
          final product = item.product;
          if (product.stockMode == AppConstants.stockModeDirect) {
            final deltaMilli = -(item.quantity * FixedPointMath.scale);
            final newBalance = product.stockQtyMilli + deltaMilli;
            await txn.update(
              DatabaseTables.products,
              <String, Object?>{
                'stock_qty_milli': newBalance,
                'updated_at': isoNow,
              },
              where: 'id = ?',
              whereArgs: <Object?>[product.id],
            );
            await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
              'id': IdGenerator.newUuid(),
              'item_type': 'PRODUCT',
              'product_id': product.id,
              'ingredient_id': null,
              'movement_type': 'SALE',
              'quantity_delta_milli': deltaMilli,
              'balance_after_milli': newBalance,
              'unit_cost_milli':
                  product.hppAmount * AppConstants.fixedPointScale,
              'reference_type': 'TRANSACTION',
              'reference_id': txnId,
              'notes': 'Penjualan $txnNumber',
              'created_at': isoNow,
            });
          }
        }

        for (final reqEntry in recipeRequirementsByIngredient.entries) {
          final ing = ingredientSnapshots[reqEntry.key]!;
          final currentQty = (ing['stock_qty_milli'] as int?) ?? 0;
          final avgCost = (ing['avg_unit_cost_milli'] as int?) ?? 0;
          final deltaMilli = -reqEntry.value;
          final newBalance = currentQty + deltaMilli;
          await txn.update(
            DatabaseTables.ingredients,
            <String, Object?>{
              'stock_qty_milli': newBalance,
              'updated_at': isoNow,
            },
            where: 'id = ?',
            whereArgs: <Object?>[reqEntry.key],
          );
          await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
            'id': IdGenerator.newUuid(),
            'item_type': 'INGREDIENT',
            'product_id': null,
            'ingredient_id': reqEntry.key,
            'movement_type': 'SALE',
            'quantity_delta_milli': deltaMilli,
            'balance_after_milli': newBalance,
            'unit_cost_milli': avgCost,
            'reference_type': 'TRANSACTION',
            'reference_id': txnId,
            'notes': 'Pemakaian resep $txnNumber',
            'created_at': isoNow,
          });
        }
      }

      // 11. Catat arus kas masuk (dipisahkan oleh is_simulation)
      if (calc.grandTotal > 0) {
        await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'movement_date': businessDate,
          'direction': 'IN',
          'source_type': 'SALE',
          'source_id': txnId,
          'amount': calc.grandTotal,
          'description': isSimulation
              ? 'Penjualan simulasi $txnNumber'
              : 'Penjualan $txnNumber',
          'is_simulation': isSimulation ? 1 : 0,
          'created_at': isoNow,
        });
      }

      // 12. Audit log
      await _auditLogService.log(
        action: 'TRANSACTION_COMPLETED',
        entityType: 'TRANSACTION',
        entityId: txnId,
        summary: 'Transaksi $txnNumber selesai',
        metadata: <String, Object?>{
          'grand_total': calc.grandTotal,
          'payment_method': request.paymentMethod,
          'is_simulation': isSimulation,
        },
        executor: txn,
      );
    });

    final detail = await getTransactionDetail(txnId);
    if (detail == null) {
      throw const DatabaseException('Gagal memuat detail transaksi tersimpan');
    }
    return detail;
  }

  /// Membatalkan (VOID) atau meretur (RETURN) transaksi tanpa menghapus histori.
  Future<TransactionDetailEntity> reverseTransaction({
    required String transactionId,
    required String reversalType,
    required String reason,
    DateTime? now,
  }) async {
    if (reversalType != 'VOID' && reversalType != 'RETURN') {
      throw const ValidationException('Jenis pembatalan tidak valid');
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const ValidationException('Alasan pembatalan/retur wajib diisi');
    }

    final current = now ?? DateTime.now();
    final businessDate = DateFormatter.toIsoDate(current);
    final isoNow = DateFormatter.nowIsoUtc();

    await _appDatabase.runInTransaction((txn) async {
      final txnRows = await txn.query(
        DatabaseTables.transactions,
        where: 'id = ?',
        whereArgs: <Object?>[transactionId],
        limit: 1,
      );
      if (txnRows.isEmpty) {
        throw const ValidationException('Transaksi tidak ditemukan');
      }
      final header = TransactionEntity.fromMap(txnRows.first);
      if (header.paymentStatus != AppConstants.statusPaid) {
        throw const ValidationException(
          'Hanya transaksi berstatus lunas yang dapat dibatalkan atau diretur.',
        );
      }

      final existingRev = await txn.query(
        DatabaseTables.transactionReversals,
        columns: const <String>['id'],
        where: 'transaction_id = ?',
        whereArgs: <Object?>[transactionId],
        limit: 1,
      );
      if (existingRev.isNotEmpty) {
        throw const ValidationException(
          'Transaksi ini sudah pernah dibatalkan atau diretur.',
        );
      }

      final nextStatus = reversalType == 'VOID'
          ? AppConstants.statusVoided
          : AppConstants.statusReturned;

      await txn.update(
        DatabaseTables.transactions,
        <String, Object?>{'payment_status': nextStatus, 'updated_at': isoNow},
        where: 'id = ?',
        whereArgs: <Object?>[transactionId],
      );

      await txn.update(
        DatabaseTables.payments,
        <String, Object?>{'status': 'REVERSED'},
        where: 'transaction_id = ?',
        whereArgs: <Object?>[transactionId],
      );

      final reversalId = IdGenerator.newUuid();
      await txn.insert(DatabaseTables.transactionReversals, <String, Object?>{
        'id': reversalId,
        'transaction_id': transactionId,
        'reversal_type': reversalType,
        'reason': trimmedReason,
        'reversed_amount': header.netSales,
        'reversed_hpp': header.totalHpp,
        'is_simulation': header.isSimulation ? 1 : 0,
        'created_at': isoNow,
      });

      if (!header.isSimulation) {
        final movements = await txn.query(
          DatabaseTables.stockMovements,
          where:
              'reference_type = ? AND reference_id = ? AND movement_type = ?',
          whereArgs: <Object?>['TRANSACTION', transactionId, 'SALE'],
        );

        for (final move in movements) {
          final itemType = move['item_type'] as String;
          final deltaMilli = move['quantity_delta_milli'] as int;
          final restoreMilli = deltaMilli.abs();
          final unitCost = (move['unit_cost_milli'] as int?) ?? 0;

          if (itemType == 'PRODUCT' && move['product_id'] != null) {
            final productId = move['product_id'] as String;
            final pRows = await txn.query(
              DatabaseTables.products,
              columns: const <String>['stock_qty_milli'],
              where: 'id = ?',
              whereArgs: <Object?>[productId],
              limit: 1,
            );
            if (pRows.isNotEmpty) {
              final currentQty = (pRows.first['stock_qty_milli'] as int?) ?? 0;
              final newQty = currentQty + restoreMilli;
              await txn.update(
                DatabaseTables.products,
                <String, Object?>{
                  'stock_qty_milli': newQty,
                  'updated_at': isoNow,
                },
                where: 'id = ?',
                whereArgs: <Object?>[productId],
              );
              await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
                'id': IdGenerator.newUuid(),
                'item_type': 'PRODUCT',
                'product_id': productId,
                'ingredient_id': null,
                'movement_type': 'REVERSAL_IN',
                'quantity_delta_milli': restoreMilli,
                'balance_after_milli': newQty,
                'unit_cost_milli': unitCost,
                'reference_type': 'REVERSAL',
                'reference_id': reversalId,
                'notes': 'Pembalikan $reversalType ${header.transactionNumber}',
                'created_at': isoNow,
              });
            }
          } else if (itemType == 'INGREDIENT' &&
              move['ingredient_id'] != null) {
            final ingredientId = move['ingredient_id'] as String;
            final iRows = await txn.query(
              DatabaseTables.ingredients,
              columns: const <String>['stock_qty_milli'],
              where: 'id = ?',
              whereArgs: <Object?>[ingredientId],
              limit: 1,
            );
            if (iRows.isNotEmpty) {
              final currentQty = (iRows.first['stock_qty_milli'] as int?) ?? 0;
              final newQty = currentQty + restoreMilli;
              await txn.update(
                DatabaseTables.ingredients,
                <String, Object?>{
                  'stock_qty_milli': newQty,
                  'updated_at': isoNow,
                },
                where: 'id = ?',
                whereArgs: <Object?>[ingredientId],
              );
              await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
                'id': IdGenerator.newUuid(),
                'item_type': 'INGREDIENT',
                'product_id': null,
                'ingredient_id': ingredientId,
                'movement_type': 'REVERSAL_IN',
                'quantity_delta_milli': restoreMilli,
                'balance_after_milli': newQty,
                'unit_cost_milli': unitCost,
                'reference_type': 'REVERSAL',
                'reference_id': reversalId,
                'notes': 'Pembalikan $reversalType ${header.transactionNumber}',
                'created_at': isoNow,
              });
            }
          }
        }
      }

      if (header.grandTotal > 0) {
        await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'movement_date': businessDate,
          'direction': 'OUT',
          'source_type': 'REVERSAL',
          'source_id': reversalId,
          'amount': header.grandTotal,
          'description':
              '$reversalType ${header.transactionNumber}: $trimmedReason',
          'is_simulation': header.isSimulation ? 1 : 0,
          'created_at': isoNow,
        });
      }

      await _auditLogService.log(
        action: reversalType == 'VOID'
            ? 'TRANSACTION_VOIDED'
            : 'TRANSACTION_RETURNED',
        entityType: 'TRANSACTION',
        entityId: transactionId,
        summary: '$reversalType ${header.transactionNumber}',
        metadata: <String, Object?>{'reason': trimmedReason},
        executor: txn,
      );
    });

    final updated = await getTransactionDetail(transactionId);
    if (updated == null) {
      throw const DatabaseException(
        'Gagal memuat transaksi setelah pembalikan',
      );
    }
    return updated;
  }

  Future<List<TransactionEntity>> getTransactions({
    TransactionFilter filter = const TransactionFilter(),
    int limit = 20,
    int offset = 0,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];

    final search = filter.searchQuery.trim();
    if (search.isNotEmpty) {
      conditions.add('LOWER(transaction_number) LIKE ?');
      args.add('%${search.toLowerCase()}%');
    }
    if (filter.dateFrom != null && filter.dateFrom!.isNotEmpty) {
      conditions.add('business_date >= ?');
      args.add(filter.dateFrom);
    }
    if (filter.dateTo != null && filter.dateTo!.isNotEmpty) {
      conditions.add('business_date <= ?');
      args.add(filter.dateTo);
    }
    if (filter.paymentMethod != null && filter.paymentMethod!.isNotEmpty) {
      conditions.add('payment_method = ?');
      args.add(filter.paymentMethod);
    }
    if (filter.paymentStatus != null && filter.paymentStatus!.isNotEmpty) {
      conditions.add('payment_status = ?');
      args.add(filter.paymentStatus);
    }
    switch (filter.simulationFilter) {
      case SimulationFilter.all:
        break;
      case SimulationFilter.realOnly:
        conditions.add('is_simulation = 0');
      case SimulationFilter.simulationOnly:
        conditions.add('is_simulation = 1');
    }

    final whereClause = conditions.isEmpty ? null : conditions.join(' AND ');
    final rows = await db.query(
      DatabaseTables.transactions,
      where: whereClause,
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(TransactionEntity.fromMap).toList();
  }

  Future<TransactionDetailEntity?> getTransactionDetail(
    String transactionId,
  ) async {
    final db = await _appDatabase.database;
    final txnRows = await db.query(
      DatabaseTables.transactions,
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
      limit: 1,
    );
    if (txnRows.isEmpty) return null;

    final itemRows = await db.query(
      DatabaseTables.transactionItems,
      where: 'transaction_id = ?',
      whereArgs: <Object?>[transactionId],
      orderBy: 'created_at ASC',
    );
    final paymentRows = await db.query(
      DatabaseTables.payments,
      where: 'transaction_id = ?',
      whereArgs: <Object?>[transactionId],
      limit: 1,
    );
    final reversalRows = await db.query(
      DatabaseTables.transactionReversals,
      where: 'transaction_id = ?',
      whereArgs: <Object?>[transactionId],
      limit: 1,
    );

    return TransactionDetailEntity(
      transaction: TransactionEntity.fromMap(txnRows.first),
      items: itemRows.map(TransactionItemEntity.fromMap).toList(),
      payment: paymentRows.isNotEmpty
          ? PaymentEntity.fromMap(paymentRows.first)
          : null,
      reversal: reversalRows.isNotEmpty
          ? TransactionReversalEntity.fromMap(reversalRows.first)
          : null,
    );
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
