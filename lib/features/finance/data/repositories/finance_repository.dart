import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/finance_entities.dart';
import '../../domain/services/finance_calculator.dart';

/// Repository manajemen keuangan lokal: Modal, Pengeluaran, Pendapatan Lain,
/// Buku Arus Kas, dan Kalkulasi Laba Rugi.
class FinanceRepository {
  FinanceRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  // --- MODAL USAHA ---

  Future<List<CapitalMovementEntity>> getCapitalMovements({
    String? dateFrom,
    String? dateTo,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('movement_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('movement_date <= ?');
      args.add(dateTo);
    }

    final rows = await db.query(
      DatabaseTables.capitalMovements,
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'movement_date DESC, created_at DESC',
    );
    return rows.map(CapitalMovementEntity.fromMap).toList();
  }

  Future<CapitalSummary> getCapitalSummary() async {
    final movements = await getCapitalMovements();
    return FinanceCalculator.calculateCapitalSummary(movements);
  }

  Future<CapitalMovementEntity> recordCapitalMovement({
    required String movementType,
    required int amount,
    required DateTime date,
    String? notes,
  }) async {
    if (movementType != 'INITIAL' &&
        movementType != 'DEPOSIT' &&
        movementType != 'WITHDRAWAL') {
      throw const ValidationException('Jenis transaksi modal tidak valid');
    }
    if (amount <= 0) {
      throw const ValidationException('Nominal modal harus lebih dari Rp0');
    }

    final id = IdGenerator.newUuid();
    final movementDate = DateFormatter.toIsoDate(date);
    final isoNow = DateFormatter.nowIsoUtc();
    final cleanNotes = _nullIfBlank(notes);
    final isWithdrawal = movementType == 'WITHDRAWAL';
    final defaultDesc = movementType == 'INITIAL'
        ? 'Setoran modal awal usaha'
        : isWithdrawal
        ? 'Penarikan modal oleh pemilik'
        : 'Penambahan modal usaha';

    await _appDatabase.runInTransaction((txn) async {
      await txn.insert(DatabaseTables.capitalMovements, <String, Object?>{
        'id': id,
        'movement_type': movementType,
        'movement_date': movementDate,
        'amount': amount,
        'notes': cleanNotes,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
        'id': IdGenerator.newUuid(),
        'movement_date': movementDate,
        'direction': isWithdrawal ? 'OUT' : 'IN',
        'source_type': isWithdrawal ? 'CAPITAL_OUT' : 'CAPITAL_IN',
        'source_id': id,
        'amount': amount,
        'description': cleanNotes ?? defaultDesc,
        'is_simulation': 0,
        'created_at': isoNow,
      });

      await _auditLogService.log(
        action: 'CAPITAL_RECORDED',
        entityType: 'CAPITAL',
        entityId: id,
        summary: '$defaultDesc sebesar Rp$amount',
        executor: txn,
      );
    });

    return CapitalMovementEntity(
      id: id,
      movementType: movementType,
      movementDate: movementDate,
      amount: amount,
      notes: cleanNotes,
      createdAt: isoNow,
      updatedAt: isoNow,
    );
  }

  // --- KATEGORI PENGELUARAN ---

  Future<List<ExpenseCategoryEntity>> getExpenseCategories({
    bool includeInactive = false,
  }) async {
    final db = await _appDatabase.database;
    final whereClause = includeInactive ? '' : 'WHERE ec.is_active = 1';
    final rows = await db.rawQuery('''
      SELECT
        ec.*,
        COUNT(e.id) AS expense_count
      FROM ${DatabaseTables.expenseCategories} ec
      LEFT JOIN ${DatabaseTables.expenses} e ON e.expense_category_id = ec.id
      $whereClause
      GROUP BY ec.id
      ORDER BY ec.is_default DESC, LOWER(ec.name) ASC
    ''');
    return rows.map(ExpenseCategoryEntity.fromMap).toList();
  }

  Future<ExpenseCategoryEntity> createExpenseCategory({
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori pengeluaran wajib diisi');
    }

    final db = await _appDatabase.database;
    final dup = await db.query(
      DatabaseTables.expenseCategories,
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: <Object?>[trimmed],
      limit: 1,
    );
    if (dup.isNotEmpty) {
      throw ValidationException('Kategori "$trimmed" sudah ada');
    }

    final id = IdGenerator.newUuid();
    final isoNow = DateFormatter.nowIsoUtc();
    await db.insert(DatabaseTables.expenseCategories, <String, Object?>{
      'id': id,
      'name': trimmed,
      'is_default': 0,
      'is_active': 1,
      'created_at': isoNow,
      'updated_at': isoNow,
    });

    await _auditLogService.log(
      action: 'EXPENSE_CATEGORY_CREATED',
      entityType: 'EXPENSE_CATEGORY',
      entityId: id,
      summary: 'Kategori pengeluaran "$trimmed" ditambahkan',
    );

    return ExpenseCategoryEntity(
      id: id,
      name: trimmed,
      isDefault: false,
      isActive: true,
      createdAt: isoNow,
      updatedAt: isoNow,
    );
  }

  Future<void> updateExpenseCategory({
    required String id,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori pengeluaran wajib diisi');
    }
    final db = await _appDatabase.database;
    final dup = await db.query(
      DatabaseTables.expenseCategories,
      where: 'LOWER(name) = LOWER(?) AND id != ?',
      whereArgs: <Object?>[trimmed, id],
      limit: 1,
    );
    if (dup.isNotEmpty) {
      throw ValidationException('Kategori "$trimmed" sudah ada');
    }
    final updated = await db.update(
      DatabaseTables.expenseCategories,
      <String, Object?>{
        'name': trimmed,
        'updated_at': DateFormatter.nowIsoUtc(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (updated == 0) {
      throw const ValidationException('Kategori pengeluaran tidak ditemukan');
    }
  }

  Future<void> deleteExpenseCategory(String id) async {
    final db = await _appDatabase.database;
    final refs = await db.query(
      DatabaseTables.expenses,
      columns: const <String>['id'],
      where: 'expense_category_id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (refs.isNotEmpty) {
      throw const ValidationException(
        'Kategori sudah digunakan pada catatan pengeluaran dan tidak dapat dihapus.',
      );
    }
    final deleted = await db.delete(
      DatabaseTables.expenseCategories,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (deleted == 0) {
      throw const ValidationException('Kategori pengeluaran tidak ditemukan');
    }
  }

  // --- PENGELUARAN OPERASIONAL & BEBAN LAIN ---

  Future<List<ExpenseEntity>> getExpenses({
    String? dateFrom,
    String? dateTo,
    String? categoryId,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('e.expense_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('e.expense_date <= ?');
      args.add(dateTo);
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      conditions.add('e.expense_category_id = ?');
      args.add(categoryId);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        e.*,
        ec.name AS category_name
      FROM ${DatabaseTables.expenses} e
      LEFT JOIN ${DatabaseTables.expenseCategories} ec
        ON ec.id = e.expense_category_id
      $whereClause
      ORDER BY e.expense_date DESC, e.created_at DESC
    ''', args);
    return rows.map(ExpenseEntity.fromMap).toList();
  }

  Future<ExpenseEntity> recordExpense({
    required String expenseCategoryId,
    required int amount,
    required DateTime date,
    String expenseType = 'OPERATIONAL',
    String? notes,
  }) async {
    if (amount <= 0) {
      throw const ValidationException(
        'Nominal pengeluaran harus lebih dari Rp0',
      );
    }
    if (expenseType != 'OPERATIONAL' && expenseType != 'OTHER') {
      throw const ValidationException('Jenis pengeluaran tidak valid');
    }

    final id = IdGenerator.newUuid();
    final expenseDate = DateFormatter.toIsoDate(date);
    final isoNow = DateFormatter.nowIsoUtc();
    final cleanNotes = _nullIfBlank(notes);
    String? categoryName;

    await _appDatabase.runInTransaction((txn) async {
      final catRows = await txn.query(
        DatabaseTables.expenseCategories,
        columns: const <String>['id', 'name'],
        where: 'id = ?',
        whereArgs: <Object?>[expenseCategoryId],
        limit: 1,
      );
      if (catRows.isEmpty) {
        throw const ValidationException('Kategori pengeluaran tidak ditemukan');
      }
      categoryName = catRows.first['name'] as String;

      await txn.insert(DatabaseTables.expenses, <String, Object?>{
        'id': id,
        'expense_category_id': expenseCategoryId,
        'expense_date': expenseDate,
        'amount': amount,
        'expense_type': expenseType,
        'notes': cleanNotes,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
        'id': IdGenerator.newUuid(),
        'movement_date': expenseDate,
        'direction': 'OUT',
        'source_type': 'EXPENSE',
        'source_id': id,
        'amount': amount,
        'description': cleanNotes ?? 'Pengeluaran: $categoryName',
        'is_simulation': 0,
        'created_at': isoNow,
      });

      await _auditLogService.log(
        action: 'EXPENSE_RECORDED',
        entityType: 'EXPENSE',
        entityId: id,
        summary: 'Pengeluaran $categoryName sebesar Rp$amount',
        executor: txn,
      );
    });

    return ExpenseEntity(
      id: id,
      expenseCategoryId: expenseCategoryId,
      categoryName: categoryName,
      expenseDate: expenseDate,
      amount: amount,
      expenseType: expenseType,
      notes: cleanNotes,
      createdAt: isoNow,
      updatedAt: isoNow,
    );
  }

  Future<void> deleteExpense(String id) async {
    await _appDatabase.runInTransaction((txn) async {
      await txn.delete(
        DatabaseTables.cashMovements,
        where: 'source_type = ? AND source_id = ?',
        whereArgs: <Object?>['EXPENSE', id],
      );
      final deleted = await txn.delete(
        DatabaseTables.expenses,
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (deleted == 0) {
        throw const ValidationException('Catatan pengeluaran tidak ditemukan');
      }
      await _auditLogService.log(
        action: 'EXPENSE_DELETED',
        entityType: 'EXPENSE',
        entityId: id,
        summary: 'Catatan pengeluaran dihapus',
        executor: txn,
      );
    });
  }

  // --- PENDAPATAN LAIN ---

  Future<List<OtherIncomeEntity>> getOtherIncomes({
    String? dateFrom,
    String? dateTo,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('income_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('income_date <= ?');
      args.add(dateTo);
    }

    final rows = await db.query(
      DatabaseTables.otherIncomes,
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'income_date DESC, created_at DESC',
    );
    return rows.map(OtherIncomeEntity.fromMap).toList();
  }

  Future<OtherIncomeEntity> recordOtherIncome({
    required String title,
    required int amount,
    required DateTime date,
    String? notes,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const ValidationException('Judul pendapatan lain wajib diisi');
    }
    if (amount <= 0) {
      throw const ValidationException(
        'Nominal pendapatan harus lebih dari Rp0',
      );
    }

    final id = IdGenerator.newUuid();
    final incomeDate = DateFormatter.toIsoDate(date);
    final isoNow = DateFormatter.nowIsoUtc();
    final cleanNotes = _nullIfBlank(notes);

    await _appDatabase.runInTransaction((txn) async {
      await txn.insert(DatabaseTables.otherIncomes, <String, Object?>{
        'id': id,
        'income_date': incomeDate,
        'title': trimmedTitle,
        'amount': amount,
        'notes': cleanNotes,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
        'id': IdGenerator.newUuid(),
        'movement_date': incomeDate,
        'direction': 'IN',
        'source_type': 'OTHER_INCOME',
        'source_id': id,
        'amount': amount,
        'description': 'Pendapatan lain: $trimmedTitle',
        'is_simulation': 0,
        'created_at': isoNow,
      });

      await _auditLogService.log(
        action: 'OTHER_INCOME_RECORDED',
        entityType: 'OTHER_INCOME',
        entityId: id,
        summary: 'Pendapatan lain "$trimmedTitle" sebesar Rp$amount',
        executor: txn,
      );
    });

    return OtherIncomeEntity(
      id: id,
      incomeDate: incomeDate,
      title: trimmedTitle,
      amount: amount,
      notes: cleanNotes,
      createdAt: isoNow,
      updatedAt: isoNow,
    );
  }

  Future<void> deleteOtherIncome(String id) async {
    await _appDatabase.runInTransaction((txn) async {
      await txn.delete(
        DatabaseTables.cashMovements,
        where: 'source_type = ? AND source_id = ?',
        whereArgs: <Object?>['OTHER_INCOME', id],
      );
      final deleted = await txn.delete(
        DatabaseTables.otherIncomes,
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (deleted == 0) {
        throw const ValidationException(
          'Catatan pendapatan lain tidak ditemukan',
        );
      }
      await _auditLogService.log(
        action: 'OTHER_INCOME_DELETED',
        entityType: 'OTHER_INCOME',
        entityId: id,
        summary: 'Catatan pendapatan lain dihapus',
        executor: txn,
      );
    });
  }

  // --- ARUS KAS & SALDO KAS ---

  Future<int> getCashBalance({bool isSimulation = false}) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(
        SUM(CASE WHEN direction = 'IN' THEN amount ELSE -amount END),
        0
      ) AS balance
      FROM ${DatabaseTables.cashMovements}
      WHERE is_simulation = ?
    ''',
      <Object?>[isSimulation ? 1 : 0],
    );
    return (rows.first['balance'] as int?) ?? 0;
  }

  Future<List<CashMovementEntity>> getCashMovements({
    String? dateFrom,
    String? dateTo,
    String? direction,
    bool isSimulation = false,
    int limit = 100,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>['is_simulation = ?'];
    final args = <Object?>[isSimulation ? 1 : 0];

    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('movement_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('movement_date <= ?');
      args.add(dateTo);
    }
    if (direction != null && direction.isNotEmpty) {
      conditions.add('direction = ?');
      args.add(direction);
    }

    final rows = await db.query(
      DatabaseTables.cashMovements,
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'movement_date DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(CashMovementEntity.fromMap).toList();
  }

  Future<CashFlowSummary> getCashFlowSummary({
    String? dateFrom,
    String? dateTo,
    bool isSimulation = false,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>['is_simulation = ?'];
    final args = <Object?>[isSimulation ? 1 : 0];

    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('movement_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('movement_date <= ?');
      args.add(dateTo);
    }

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN direction = 'IN' THEN amount ELSE 0 END), 0) AS total_in,
        COALESCE(SUM(CASE WHEN direction = 'OUT' THEN amount ELSE 0 END), 0) AS total_out
      FROM ${DatabaseTables.cashMovements}
      WHERE ${conditions.join(' AND ')}
    ''', args);

    final totalIn = (rows.first['total_in'] as int?) ?? 0;
    final totalOut = (rows.first['total_out'] as int?) ?? 0;
    final currentBalance = await getCashBalance(isSimulation: isSimulation);

    return CashFlowSummary(
      totalIn: totalIn,
      totalOut: totalOut,
      netChange: totalIn - totalOut,
      currentBalance: currentBalance,
    );
  }

  // --- LABA RUGI ---

  Future<ProfitLossSummary> getProfitLossSummary({
    String? dateFrom,
    String? dateTo,
    bool isSimulation = false,
  }) async {
    final db = await _appDatabase.database;

    final txnConditions = <String>['is_simulation = ?'];
    final txnArgs = <Object?>[isSimulation ? 1 : 0];
    if (dateFrom != null && dateFrom.isNotEmpty) {
      txnConditions.add('business_date >= ?');
      txnArgs.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      txnConditions.add('business_date <= ?');
      txnArgs.add(dateTo);
    }
    final txnWhere = txnConditions.join(' AND ');

    final txnRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN payment_status IN ('${AppConstants.statusPaid}', '${AppConstants.statusReturned}') THEN subtotal ELSE 0 END), 0) AS omzet,
        COALESCE(SUM(CASE WHEN payment_status IN ('${AppConstants.statusPaid}', '${AppConstants.statusReturned}') THEN discount_amount ELSE 0 END), 0) AS total_discount,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusReturned}' THEN net_sales ELSE 0 END), 0) AS sales_returns,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN total_hpp ELSE 0 END), 0) AS total_hpp,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN tax_amount ELSE 0 END), 0) AS tax_collected,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN 1 ELSE 0 END), 0) AS txn_count
      FROM ${DatabaseTables.transactions}
      WHERE $txnWhere
    ''', txnArgs);

    final itemRows = await db.rawQuery('''
      SELECT COALESCE(SUM(ti.quantity), 0) AS qty_sold
      FROM ${DatabaseTables.transactionItems} ti
      INNER JOIN ${DatabaseTables.transactions} t ON t.id = ti.transaction_id
      WHERE t.is_simulation = ?
        AND t.payment_status = '${AppConstants.statusPaid}'
        ${dateFrom != null && dateFrom.isNotEmpty ? 'AND t.business_date >= ?' : ''}
        ${dateTo != null && dateTo.isNotEmpty ? 'AND t.business_date <= ?' : ''}
    ''', txnArgs);

    var otherIncome = 0;
    var operationalExpenses = 0;
    var otherExpenses = 0;

    if (!isSimulation) {
      final incConds = <String>[];
      final incArgs = <Object?>[];
      if (dateFrom != null && dateFrom.isNotEmpty) {
        incConds.add('income_date >= ?');
        incArgs.add(dateFrom);
      }
      if (dateTo != null && dateTo.isNotEmpty) {
        incConds.add('income_date <= ?');
        incArgs.add(dateTo);
      }
      final incRows = await db.rawQuery('''
        SELECT COALESCE(SUM(amount), 0) AS total_other_income
        FROM ${DatabaseTables.otherIncomes}
        ${incConds.isEmpty ? '' : 'WHERE ${incConds.join(' AND ')}'}
      ''', incArgs);
      otherIncome = (incRows.first['total_other_income'] as int?) ?? 0;

      final expConds = <String>[];
      final expArgs = <Object?>[];
      if (dateFrom != null && dateFrom.isNotEmpty) {
        expConds.add('expense_date >= ?');
        expArgs.add(dateFrom);
      }
      if (dateTo != null && dateTo.isNotEmpty) {
        expConds.add('expense_date <= ?');
        expArgs.add(dateTo);
      }
      final expRows = await db.rawQuery('''
        SELECT
          COALESCE(SUM(CASE WHEN expense_type = 'OPERATIONAL' THEN amount ELSE 0 END), 0) AS op_exp,
          COALESCE(SUM(CASE WHEN expense_type = 'OTHER' THEN amount ELSE 0 END), 0) AS other_exp
        FROM ${DatabaseTables.expenses}
        ${expConds.isEmpty ? '' : 'WHERE ${expConds.join(' AND ')}'}
      ''', expArgs);
      operationalExpenses = (expRows.first['op_exp'] as int?) ?? 0;
      otherExpenses = (expRows.first['other_exp'] as int?) ?? 0;
    }

    final row = txnRows.first;
    return FinanceCalculator.calculateProfitLoss(
      omzet: (row['omzet'] as int?) ?? 0,
      totalDiscount: (row['total_discount'] as int?) ?? 0,
      salesReturns: (row['sales_returns'] as int?) ?? 0,
      totalHpp: (row['total_hpp'] as int?) ?? 0,
      otherIncome: otherIncome,
      operationalExpenses: operationalExpenses,
      otherExpenses: otherExpenses,
      taxCollected: (row['tax_collected'] as int?) ?? 0,
      transactionCount: (row['txn_count'] as int?) ?? 0,
      totalItemsSold: (itemRows.first['qty_sold'] as int?) ?? 0,
    );
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
