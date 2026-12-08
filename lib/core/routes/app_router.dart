import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/authentication/presentation/pages/pin_lock_page.dart';
import '../../features/authentication/presentation/pages/pin_settings_page.dart';
import '../../features/cashier/presentation/pages/cashier_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/finance/presentation/pages/capital_management_page.dart';
import '../../features/finance/presentation/pages/cash_flow_page.dart';
import '../../features/finance/presentation/pages/expense_categories_page.dart';
import '../../features/finance/presentation/pages/expenses_page.dart';
import '../../features/finance/presentation/pages/finance_overview_page.dart';
import '../../features/finance/presentation/pages/other_incomes_page.dart';
import '../../features/inventory/presentation/pages/inventory_page.dart';
import '../../features/inventory/presentation/pages/product_recipe_page.dart';
import '../../features/inventory/presentation/pages/purchase_form_page.dart';
import '../../features/inventory/presentation/pages/stock_movements_page.dart';
import '../../features/inventory/presentation/pages/suppliers_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/payments/presentation/pages/qris_simulation_page.dart';
import '../../features/products/presentation/pages/categories_page.dart';
import '../../features/products/presentation/pages/product_form_page.dart';
import '../../features/products/presentation/pages/products_page.dart';
import '../../features/reports/presentation/pages/reports_page.dart';
import '../../features/settings/presentation/pages/backup_restore_page.dart';
import '../../features/settings/presentation/pages/edit_business_profile_page.dart';
import '../../features/settings/presentation/pages/profile_page.dart';
import '../../features/settings/presentation/pages/tax_settings_page.dart';
import '../../features/transactions/presentation/pages/receipt_page.dart';
import '../../features/transactions/presentation/pages/transaction_detail_page.dart';
import '../../features/transactions/presentation/pages/transactions_page.dart';
import '../../shared/providers/app_bootstrap_provider.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../constants/route_paths.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Konfigurasi GoRouter utama UsahaFlow dengan redirect Onboarding & PIN Lokal.
final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ref.watch(routerRefreshProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final bootstrap = ref.read(appBootstrapProvider);
      final location = state.matchedLocation;

      if (bootstrap.isLoading) {
        return location == RoutePaths.splash ? null : RoutePaths.splash;
      }

      if (!bootstrap.onboardingCompleted) {
        return location == RoutePaths.onboarding ? null : RoutePaths.onboarding;
      }

      if (bootstrap.pinEnabled && !bootstrap.isUnlocked) {
        return location == RoutePaths.pinLock ? null : RoutePaths.pinLock;
      }

      if (location == RoutePaths.splash ||
          location == RoutePaths.onboarding ||
          location == RoutePaths.pinLock) {
        return RoutePaths.dashboard;
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: RoutePaths.splash,
        name: 'splash',
        builder: (context, state) => const Scaffold(
          body: AppLoadingState(message: 'Menyiapkan UsahaFlow...'),
        ),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: RoutePaths.pinLock,
        name: 'pinLock',
        builder: (context, state) => const PinLockPage(),
      ),
      GoRoute(
        path: RoutePaths.categories,
        name: 'categories',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CategoriesPage(),
      ),
      GoRoute(
        path: RoutePaths.productForm,
        name: 'productForm',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            ProductFormPage(productId: state.uri.queryParameters['id']),
      ),
      GoRoute(
        path: RoutePaths.productRecipe,
        name: 'productRecipe',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            ProductRecipePage(productId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.inventory,
        name: 'inventory',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const InventoryPage(),
      ),
      GoRoute(
        path: RoutePaths.purchaseForm,
        name: 'purchaseForm',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PurchaseFormPage(),
      ),
      GoRoute(
        path: RoutePaths.suppliers,
        name: 'suppliers',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SuppliersPage(),
      ),
      GoRoute(
        path: RoutePaths.stockMovements,
        name: 'stockMovements',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const StockMovementsPage(),
      ),
      GoRoute(
        path: RoutePaths.qrisSimulation,
        name: 'qrisSimulation',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const QrisSimulationPage(),
      ),
      GoRoute(
        path: RoutePaths.transactions,
        name: 'transactions',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const TransactionsPage(),
      ),
      GoRoute(
        path: RoutePaths.transactionDetail,
        name: 'transactionDetail',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            TransactionDetailPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.receipt,
        name: 'receipt',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            ReceiptPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.finance,
        name: 'finance',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const FinanceOverviewPage(),
      ),
      GoRoute(
        path: RoutePaths.capital,
        name: 'capital',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CapitalManagementPage(),
      ),
      GoRoute(
        path: RoutePaths.expenses,
        name: 'expenses',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ExpensesPage(),
      ),
      GoRoute(
        path: RoutePaths.expenseCategories,
        name: 'expenseCategories',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ExpenseCategoriesPage(),
      ),
      GoRoute(
        path: RoutePaths.otherIncomes,
        name: 'otherIncomes',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OtherIncomesPage(),
      ),
      GoRoute(
        path: RoutePaths.cashFlow,
        name: 'cashFlow',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CashFlowPage(),
      ),
      GoRoute(
        path: RoutePaths.pinSettings,
        name: 'pinSettings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PinSettingsPage(),
      ),
      GoRoute(
        path: RoutePaths.editProfile,
        name: 'editProfile',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EditBusinessProfilePage(),
      ),
      GoRoute(
        path: RoutePaths.taxSettings,
        name: 'taxSettings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const TaxSettingsPage(),
      ),
      GoRoute(
        path: RoutePaths.backupRestore,
        name: 'backupRestore',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const BackupRestorePage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: RoutePaths.dashboard,
                name: 'dashboard',
                builder: (context, state) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: RoutePaths.products,
                name: 'products',
                builder: (context, state) => const ProductsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: RoutePaths.cashier,
                name: 'cashier',
                builder: (context, state) => const CashierPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: RoutePaths.reports,
                name: 'reports',
                builder: (context, state) => const ReportsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: RoutePaths.profile,
                name: 'profile',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
