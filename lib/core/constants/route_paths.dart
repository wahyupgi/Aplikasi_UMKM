/// Daftar path rute navigasi GoRouter untuk UsahaFlow.
abstract final class RoutePaths {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String pinLock = '/pin-lock';

  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String categories = '/products/categories';
  static const String productForm = '/products/form';
  static const String productRecipe = '/products/:id/recipe';
  static const String cashier = '/cashier';
  static const String qrisSimulation = '/cashier/qris-simulation';
  static const String transactions = '/transactions';
  static const String transactionDetail = '/transactions/:id';
  static const String receipt = '/transactions/:id/receipt';
  static const String inventory = '/inventory';
  static const String purchaseForm = '/inventory/purchase';
  static const String suppliers = '/inventory/suppliers';
  static const String stockMovements = '/inventory/stock-movements';
  static const String finance = '/finance';
  static const String capital = '/finance/capital';
  static const String expenses = '/finance/expenses';
  static const String expenseCategories = '/finance/expense-categories';
  static const String otherIncomes = '/finance/other-incomes';
  static const String cashFlow = '/finance/cash-flow';
  static const String reports = '/reports';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String taxSettings = '/profile/tax';
  static const String backupRestore = '/profile/backup';
  static const String pinSettings = '/profile/pin';

  static String transactionDetailPath(String id) => '/transactions/$id';
  static String receiptPath(String id) => '/transactions/$id/receipt';
  static String productRecipePath(String id) => '/products/$id/recipe';
}
