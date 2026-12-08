/// Konstanta nama tabel dan definisi SQL lengkap untuk 21 tabel SQLite UsahaFlow.
abstract final class DatabaseTables {
  static const String businessProfiles = 'business_profiles';
  static const String appSettings = 'app_settings';
  static const String categories = 'categories';
  static const String products = 'products';
  static const String ingredients = 'ingredients';
  static const String productRecipes = 'product_recipes';
  static const String suppliers = 'suppliers';
  static const String purchases = 'purchases';
  static const String purchaseItems = 'purchase_items';
  static const String stockMovements = 'stock_movements';
  static const String transactions = 'transactions';
  static const String transactionItems = 'transaction_items';
  static const String payments = 'payments';
  static const String paymentSessions = 'payment_sessions';
  static const String expenseCategories = 'expense_categories';
  static const String expenses = 'expenses';
  static const String otherIncomes = 'other_incomes';
  static const String capitalMovements = 'capital_movements';
  static const String cashMovements = 'cash_movements';
  static const String transactionReversals = 'transaction_reversals';
  static const String auditLogs = 'audit_logs';

  static const List<String> allTables = <String>[
    businessProfiles,
    appSettings,
    categories,
    products,
    ingredients,
    productRecipes,
    suppliers,
    purchases,
    purchaseItems,
    stockMovements,
    transactions,
    transactionItems,
    payments,
    paymentSessions,
    expenseCategories,
    expenses,
    otherIncomes,
    capitalMovements,
    cashMovements,
    transactionReversals,
    auditLogs,
  ];
}

abstract final class DatabaseSchema {
  /// Urutan pembuatan tabel mengikuti ketergantungan foreign key.
  static const List<String> createTableStatements = <String>[
    '''
    CREATE TABLE ${DatabaseTables.businessProfiles} (
      id TEXT PRIMARY KEY,
      business_name TEXT NOT NULL,
      owner_name TEXT NOT NULL,
      business_type TEXT NOT NULL,
      address TEXT,
      phone TEXT,
      logo_path TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.appSettings} (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.categories} (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      is_demo INTEGER NOT NULL DEFAULT 0 CHECK (is_demo IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.products} (
      id TEXT PRIMARY KEY,
      category_id TEXT REFERENCES ${DatabaseTables.categories}(id) ON DELETE SET NULL,
      name TEXT NOT NULL,
      sku TEXT,
      image_path TEXT,
      selling_price INTEGER NOT NULL CHECK (selling_price >= 0),
      hpp_amount INTEGER NOT NULL DEFAULT 0 CHECK (hpp_amount >= 0),
      hpp_method TEXT NOT NULL DEFAULT 'MANUAL' CHECK (hpp_method IN ('MANUAL', 'RECIPE')),
      unit TEXT NOT NULL DEFAULT 'porsi',
      description TEXT,
      stock_mode TEXT NOT NULL DEFAULT 'NONE' CHECK (stock_mode IN ('NONE', 'DIRECT', 'RECIPE')),
      stock_qty_milli INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty_milli >= 0),
      min_stock_milli INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_milli >= 0),
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      is_available INTEGER NOT NULL DEFAULT 1 CHECK (is_available IN (0, 1)),
      is_demo INTEGER NOT NULL DEFAULT 0 CHECK (is_demo IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.suppliers} (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      phone TEXT,
      address TEXT,
      notes TEXT,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.ingredients} (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      base_unit TEXT NOT NULL CHECK (base_unit IN ('g', 'ml', 'pcs', 'porsi')),
      stock_qty_milli INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty_milli >= 0),
      min_stock_milli INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_milli >= 0),
      last_unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (last_unit_cost_milli >= 0),
      avg_unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (avg_unit_cost_milli >= 0),
      default_supplier_id TEXT REFERENCES ${DatabaseTables.suppliers}(id) ON DELETE SET NULL,
      last_purchased_at TEXT,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.productRecipes} (
      id TEXT PRIMARY KEY,
      product_id TEXT NOT NULL REFERENCES ${DatabaseTables.products}(id) ON DELETE CASCADE,
      ingredient_id TEXT NOT NULL REFERENCES ${DatabaseTables.ingredients}(id) ON DELETE RESTRICT,
      quantity_base_milli INTEGER NOT NULL CHECK (quantity_base_milli > 0),
      input_unit TEXT NOT NULL CHECK (input_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'porsi')),
      input_quantity_milli INTEGER NOT NULL CHECK (input_quantity_milli > 0),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE (product_id, ingredient_id)
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.purchases} (
      id TEXT PRIMARY KEY,
      purchase_number TEXT NOT NULL UNIQUE,
      supplier_id TEXT REFERENCES ${DatabaseTables.suppliers}(id) ON DELETE SET NULL,
      purchase_date TEXT NOT NULL,
      total_amount INTEGER NOT NULL CHECK (total_amount >= 0),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.purchaseItems} (
      id TEXT PRIMARY KEY,
      purchase_id TEXT NOT NULL REFERENCES ${DatabaseTables.purchases}(id) ON DELETE CASCADE,
      ingredient_id TEXT NOT NULL REFERENCES ${DatabaseTables.ingredients}(id) ON DELETE RESTRICT,
      input_quantity_milli INTEGER NOT NULL CHECK (input_quantity_milli > 0),
      input_unit TEXT NOT NULL CHECK (input_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'porsi')),
      base_quantity_milli INTEGER NOT NULL CHECK (base_quantity_milli > 0),
      unit_cost_base_milli INTEGER NOT NULL CHECK (unit_cost_base_milli >= 0),
      total_cost INTEGER NOT NULL CHECK (total_cost >= 0),
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.stockMovements} (
      id TEXT PRIMARY KEY,
      item_type TEXT NOT NULL CHECK (item_type IN ('PRODUCT', 'INGREDIENT')),
      product_id TEXT REFERENCES ${DatabaseTables.products}(id) ON DELETE RESTRICT,
      ingredient_id TEXT REFERENCES ${DatabaseTables.ingredients}(id) ON DELETE RESTRICT,
      movement_type TEXT NOT NULL CHECK (movement_type IN ('PURCHASE', 'SALE', 'ADJUSTMENT_IN', 'ADJUSTMENT_OUT', 'REVERSAL_IN', 'INITIAL')),
      quantity_delta_milli INTEGER NOT NULL CHECK (quantity_delta_milli != 0),
      balance_after_milli INTEGER NOT NULL CHECK (balance_after_milli >= 0),
      unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_milli >= 0),
      reference_type TEXT,
      reference_id TEXT,
      notes TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.transactions} (
      id TEXT PRIMARY KEY,
      transaction_number TEXT NOT NULL UNIQUE,
      idempotency_key TEXT NOT NULL UNIQUE,
      business_date TEXT NOT NULL,
      customer_name TEXT,
      table_number TEXT,
      order_notes TEXT,
      subtotal INTEGER NOT NULL CHECK (subtotal >= 0),
      discount_type TEXT NOT NULL DEFAULT 'NONE' CHECK (discount_type IN ('NONE', 'NOMINAL', 'PERCENT')),
      discount_value INTEGER NOT NULL DEFAULT 0 CHECK (discount_value >= 0),
      discount_amount INTEGER NOT NULL DEFAULT 0 CHECK (discount_amount >= 0 AND discount_amount <= subtotal),
      net_sales INTEGER NOT NULL CHECK (net_sales >= 0),
      tax_enabled INTEGER NOT NULL DEFAULT 0 CHECK (tax_enabled IN (0, 1)),
      tax_label TEXT NOT NULL DEFAULT 'Pajak',
      tax_rate_bps INTEGER NOT NULL DEFAULT 0 CHECK (tax_rate_bps >= 0),
      tax_amount INTEGER NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
      grand_total INTEGER NOT NULL CHECK (grand_total >= 0),
      total_hpp INTEGER NOT NULL DEFAULT 0 CHECK (total_hpp >= 0),
      gross_profit INTEGER NOT NULL DEFAULT 0,
      payment_method TEXT NOT NULL CHECK (payment_method IN ('CASH', 'QRIS_SIMULATION')),
      payment_status TEXT NOT NULL CHECK (payment_status IN ('PENDING', 'PAID', 'CANCELLED', 'VOIDED', 'RETURNED')),
      is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.transactionItems} (
      id TEXT PRIMARY KEY,
      transaction_id TEXT NOT NULL REFERENCES ${DatabaseTables.transactions}(id) ON DELETE CASCADE,
      product_id TEXT REFERENCES ${DatabaseTables.products}(id) ON DELETE RESTRICT,
      product_name_snapshot TEXT NOT NULL,
      unit_snapshot TEXT NOT NULL,
      stock_mode_snapshot TEXT NOT NULL CHECK (stock_mode_snapshot IN ('NONE', 'DIRECT', 'RECIPE')),
      selling_price_snapshot INTEGER NOT NULL CHECK (selling_price_snapshot >= 0),
      hpp_snapshot INTEGER NOT NULL CHECK (hpp_snapshot >= 0),
      quantity INTEGER NOT NULL CHECK (quantity > 0),
      line_subtotal INTEGER NOT NULL CHECK (line_subtotal >= 0),
      line_hpp INTEGER NOT NULL CHECK (line_hpp >= 0),
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.payments} (
      id TEXT PRIMARY KEY,
      transaction_id TEXT NOT NULL REFERENCES ${DatabaseTables.transactions}(id) ON DELETE CASCADE,
      payment_method TEXT NOT NULL CHECK (payment_method IN ('CASH', 'QRIS_SIMULATION')),
      status TEXT NOT NULL CHECK (status IN ('PENDING', 'SUCCESS', 'CANCELLED', 'REVERSED')),
      amount_due INTEGER NOT NULL CHECK (amount_due >= 0),
      amount_received INTEGER NOT NULL DEFAULT 0 CHECK (amount_received >= 0),
      change_amount INTEGER NOT NULL DEFAULT 0 CHECK (change_amount >= 0),
      is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1)),
      paid_at TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.paymentSessions} (
      id TEXT PRIMARY KEY,
      transaction_id TEXT REFERENCES ${DatabaseTables.transactions}(id) ON DELETE CASCADE,
      reference_code TEXT NOT NULL,
      nonce TEXT NOT NULL,
      qr_payload TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK (amount >= 0),
      status TEXT NOT NULL CHECK (status IN ('PENDING', 'SUCCESS', 'CANCELLED')),
      is_simulation INTEGER NOT NULL DEFAULT 1 CHECK (is_simulation = 1),
      expires_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.expenseCategories} (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.expenses} (
      id TEXT PRIMARY KEY,
      expense_category_id TEXT NOT NULL REFERENCES ${DatabaseTables.expenseCategories}(id) ON DELETE RESTRICT,
      expense_date TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK (amount > 0),
      expense_type TEXT NOT NULL DEFAULT 'OPERATIONAL' CHECK (expense_type IN ('OPERATIONAL', 'OTHER')),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.otherIncomes} (
      id TEXT PRIMARY KEY,
      income_date TEXT NOT NULL,
      title TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK (amount > 0),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.capitalMovements} (
      id TEXT PRIMARY KEY,
      movement_type TEXT NOT NULL CHECK (movement_type IN ('INITIAL', 'DEPOSIT', 'WITHDRAWAL')),
      movement_date TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK (amount > 0),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.cashMovements} (
      id TEXT PRIMARY KEY,
      movement_date TEXT NOT NULL,
      direction TEXT NOT NULL CHECK (direction IN ('IN', 'OUT')),
      source_type TEXT NOT NULL CHECK (source_type IN ('CAPITAL_IN', 'CAPITAL_OUT', 'SALE', 'OTHER_INCOME', 'PURCHASE', 'EXPENSE', 'REVERSAL')),
      source_id TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK (amount > 0),
      description TEXT NOT NULL,
      is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1)),
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.transactionReversals} (
      id TEXT PRIMARY KEY,
      transaction_id TEXT NOT NULL UNIQUE REFERENCES ${DatabaseTables.transactions}(id) ON DELETE RESTRICT,
      reversal_type TEXT NOT NULL CHECK (reversal_type IN ('VOID', 'RETURN')),
      reason TEXT NOT NULL,
      reversed_amount INTEGER NOT NULL CHECK (reversed_amount >= 0),
      reversed_hpp INTEGER NOT NULL DEFAULT 0 CHECK (reversed_hpp >= 0),
      is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1)),
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DatabaseTables.auditLogs} (
      id TEXT PRIMARY KEY,
      action TEXT NOT NULL,
      entity_type TEXT NOT NULL,
      entity_id TEXT,
      summary TEXT NOT NULL,
      metadata_json TEXT,
      created_at TEXT NOT NULL
    )
    ''',
  ];

  static const List<String> createIndexStatements = <String>[
    'CREATE INDEX idx_products_category_active ON ${DatabaseTables.products}(category_id, is_active, is_demo)',
    'CREATE INDEX idx_products_name ON ${DatabaseTables.products}(name)',
    'CREATE INDEX idx_product_recipes_product ON ${DatabaseTables.productRecipes}(product_id)',
    'CREATE INDEX idx_product_recipes_ingredient ON ${DatabaseTables.productRecipes}(ingredient_id)',
    'CREATE INDEX idx_purchases_date ON ${DatabaseTables.purchases}(purchase_date)',
    'CREATE INDEX idx_purchase_items_purchase ON ${DatabaseTables.purchaseItems}(purchase_id)',
    'CREATE INDEX idx_stock_movements_product_date ON ${DatabaseTables.stockMovements}(product_id, created_at)',
    'CREATE INDEX idx_stock_movements_ingredient_date ON ${DatabaseTables.stockMovements}(ingredient_id, created_at)',
    'CREATE INDEX idx_transactions_date_sim_status ON ${DatabaseTables.transactions}(business_date, is_simulation, payment_status)',
    'CREATE INDEX idx_transactions_created_at ON ${DatabaseTables.transactions}(created_at DESC)',
    'CREATE INDEX idx_transaction_items_txn ON ${DatabaseTables.transactionItems}(transaction_id)',
    'CREATE INDEX idx_transaction_items_product ON ${DatabaseTables.transactionItems}(product_id)',
    'CREATE INDEX idx_payments_txn ON ${DatabaseTables.payments}(transaction_id)',
    'CREATE INDEX idx_payment_sessions_txn ON ${DatabaseTables.paymentSessions}(transaction_id, status)',
    'CREATE INDEX idx_expenses_date_cat ON ${DatabaseTables.expenses}(expense_date, expense_category_id)',
    'CREATE INDEX idx_other_incomes_date ON ${DatabaseTables.otherIncomes}(income_date)',
    'CREATE INDEX idx_capital_movements_date ON ${DatabaseTables.capitalMovements}(movement_date, movement_type)',
    'CREATE INDEX idx_cash_movements_date_sim ON ${DatabaseTables.cashMovements}(movement_date, is_simulation, direction)',
    'CREATE INDEX idx_audit_logs_created_at ON ${DatabaseTables.auditLogs}(created_at DESC)',
  ];
}
