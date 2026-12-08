/// Satuan bahan baku dan produk beserta konversi ke satuan dasar.
abstract final class UnitConstants {
  static const String gram = 'g';
  static const String kilogram = 'kg';
  static const String milliliter = 'ml';
  static const String liter = 'l';
  static const String pcs = 'pcs';
  static const String portion = 'porsi';

  static const List<String> allUnits = <String>[
    gram,
    kilogram,
    milliliter,
    liter,
    pcs,
    portion,
  ];

  static const List<String> baseUnits = <String>[
    gram,
    milliliter,
    pcs,
    portion,
  ];

  /// Mengembalikan satuan dasar untuk satuan input yang diberikan.
  static String baseUnitFor(String unit) {
    switch (unit.toLowerCase()) {
      case kilogram:
      case gram:
        return gram;
      case liter:
      case milliliter:
        return milliliter;
      case pcs:
        return pcs;
      case portion:
        return portion;
      default:
        throw ArgumentError.value(unit, 'unit', 'Satuan tidak dikenali');
    }
  }

  /// Faktor pengali konversi dari [unit] ke satuan dasarnya.
  static int multiplierToBase(String unit) {
    switch (unit.toLowerCase()) {
      case kilogram:
      case liter:
        return 1000;
      case gram:
      case milliliter:
      case pcs:
      case portion:
        return 1;
      default:
        throw ArgumentError.value(unit, 'unit', 'Satuan tidak dikenali');
    }
  }

  /// Mengembalikan daftar satuan input yang kompatibel dengan [baseUnit].
  static List<String> compatibleUnitsFor(String baseUnit) {
    switch (baseUnit.toLowerCase()) {
      case gram:
        return const <String>[gram, kilogram];
      case milliliter:
        return const <String>[milliliter, liter];
      case pcs:
        return const <String>[pcs];
      case portion:
        return const <String>[portion];
      default:
        return <String>[baseUnit];
    }
  }

  /// Label tampilan dalam Bahasa Indonesia.
  static String displayLabel(String unit) {
    switch (unit.toLowerCase()) {
      case gram:
        return 'Gram (g)';
      case kilogram:
        return 'Kilogram (kg)';
      case milliliter:
        return 'Mililiter (ml)';
      case liter:
        return 'Liter (l)';
      case pcs:
        return 'Pcs';
      case portion:
        return 'Porsi';
      default:
        return unit;
    }
  }
}
