/// Entitas pergerakan modal (`capital_movements`).
class CapitalMovementEntity {
  const CapitalMovementEntity({
    required this.id,
    required this.movementType,
    required this.movementDate,
    required this.amount,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String movementType; // INITIAL, DEPOSIT, WITHDRAWAL
  final String movementDate;
  final int amount;
  final String? notes;
  final String createdAt;
  final String updatedAt;

  String get displayTypeLabel {
    switch (movementType) {
      case 'INITIAL':
        return 'Modal Awal';
      case 'DEPOSIT':
        return 'Tambah Modal';
      case 'WITHDRAWAL':
        return 'Penarikan Pemilik';
      default:
        return movementType;
    }
  }

  factory CapitalMovementEntity.fromMap(Map<String, Object?> map) {
    return CapitalMovementEntity(
      id: map['id'] as String,
      movementType: map['movement_type'] as String,
      movementDate: map['movement_date'] as String,
      amount: (map['amount'] as int?) ?? 0,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class CapitalSummary {
  const CapitalSummary({
    required this.initialCapital,
    required this.totalDeposits,
    required this.totalWithdrawals,
    required this.netCapital,
  });

  final int initialCapital;
  final int totalDeposits;
  final int totalWithdrawals;
  final int netCapital;

  int get totalPaidIn => initialCapital + totalDeposits;
}

class ExpenseCategoryEntity {
  const ExpenseCategoryEntity({
    required this.id,
    required this.name,
    required this.isDefault,
    required this.isActive,
    this.expenseCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final bool isDefault;
  final bool isActive;
  final int expenseCount;
  final String createdAt;
  final String updatedAt;

  factory ExpenseCategoryEntity.fromMap(Map<String, Object?> map) {
    return ExpenseCategoryEntity(
      id: map['id'] as String,
      name: map['name'] as String,
      isDefault: ((map['is_default'] as int?) ?? 0) == 1,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      expenseCount: (map['expense_count'] as int?) ?? 0,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class ExpenseEntity {
  const ExpenseEntity({
    required this.id,
    required this.expenseCategoryId,
    this.categoryName,
    required this.expenseDate,
    required this.amount,
    required this.expenseType,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String expenseCategoryId;
  final String? categoryName;
  final String expenseDate;
  final int amount;
  final String expenseType; // OPERATIONAL, OTHER
  final String? notes;
  final String createdAt;
  final String updatedAt;

  factory ExpenseEntity.fromMap(Map<String, Object?> map) {
    return ExpenseEntity(
      id: map['id'] as String,
      expenseCategoryId: map['expense_category_id'] as String,
      categoryName: map['category_name'] as String?,
      expenseDate: map['expense_date'] as String,
      amount: (map['amount'] as int?) ?? 0,
      expenseType: (map['expense_type'] as String?) ?? 'OPERATIONAL',
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class OtherIncomeEntity {
  const OtherIncomeEntity({
    required this.id,
    required this.incomeDate,
    required this.title,
    required this.amount,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String incomeDate;
  final String title;
  final int amount;
  final String? notes;
  final String createdAt;
  final String updatedAt;

  factory OtherIncomeEntity.fromMap(Map<String, Object?> map) {
    return OtherIncomeEntity(
      id: map['id'] as String,
      incomeDate: map['income_date'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as int?) ?? 0,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class CashMovementEntity {
  const CashMovementEntity({
    required this.id,
    required this.movementDate,
    required this.direction,
    required this.sourceType,
    required this.sourceId,
    required this.amount,
    required this.description,
    required this.isSimulation,
    required this.createdAt,
  });

  final String id;
  final String movementDate;
  final String direction; // IN, OUT
  final String sourceType;
  final String sourceId;
  final int amount;
  final String description;
  final bool isSimulation;
  final String createdAt;

  bool get isIn => direction == 'IN';

  factory CashMovementEntity.fromMap(Map<String, Object?> map) {
    return CashMovementEntity(
      id: map['id'] as String,
      movementDate: map['movement_date'] as String,
      direction: map['direction'] as String,
      sourceType: map['source_type'] as String,
      sourceId: map['source_id'] as String,
      amount: (map['amount'] as int?) ?? 0,
      description: map['description'] as String,
      isSimulation: ((map['is_simulation'] as int?) ?? 0) == 1,
      createdAt: map['created_at'] as String,
    );
  }
}

class CashFlowSummary {
  const CashFlowSummary({
    required this.totalIn,
    required this.totalOut,
    required this.netChange,
    required this.currentBalance,
  });

  final int totalIn;
  final int totalOut;
  final int netChange;
  final int currentBalance;
}

class ProfitLossSummary {
  const ProfitLossSummary({
    required this.omzet,
    required this.totalDiscount,
    required this.salesReturns,
    required this.netSales,
    required this.totalHpp,
    required this.grossProfit,
    required this.otherIncome,
    required this.operationalExpenses,
    required this.otherExpenses,
    required this.netProfit,
    required this.taxCollected,
    required this.grossProfitMargin,
    required this.netProfitMargin,
    required this.transactionCount,
    required this.totalItemsSold,
  });

  final int omzet;
  final int totalDiscount;
  final int salesReturns;
  final int netSales;
  final int totalHpp;
  final int grossProfit;
  final int otherIncome;
  final int operationalExpenses;
  final int otherExpenses;
  final int netProfit;
  final int taxCollected;
  final double grossProfitMargin;
  final double netProfitMargin;
  final int transactionCount;
  final int totalItemsSold;
}
