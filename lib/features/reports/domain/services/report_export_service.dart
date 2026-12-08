import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../onboarding/domain/entities/business_profile.dart';
import '../entities/report_entities.dart';

/// Layanan ekspor laporan keuangan, penjualan, pengeluaran, dan stok
/// secara penuh offline ke format PDF, Excel (.xlsx), dan CSV.
class ReportExportService {
  const ReportExportService();

  /// Menghasilkan dokumen PDF laporan terstruktur ukuran A4.
  Future<Uint8List> buildPdfBytes({
    required ReportBundle bundle,
    required BusinessProfile? businessProfile,
  }) async {
    final doc = pw.Document();
    final businessName = businessProfile?.businessName ?? AppConstants.appName;
    final ownerName = businessProfile?.ownerName ?? '-';
    final pl = bundle.profitLoss;

    final baseStyle = pw.TextStyle(font: pw.Font.helvetica(), fontSize: 9);
    final boldStyle = pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 9);
    final sectionStyle = pw.TextStyle(
      font: pw.Font.helveticaBold(),
      fontSize: 11,
      color: PdfColors.teal800,
    );
    final titleStyle = pw.TextStyle(
      font: pw.Font.helveticaBold(),
      fontSize: 15,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => <pw.Widget>[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Text(businessName, style: titleStyle),
                  pw.Text(
                    'Pemilik: $ownerName | UsahaFlow Laporan Offline',
                    style: baseStyle,
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: <pw.Widget>[
                  pw.Text('Periode: ${bundle.periodLabel}', style: boldStyle),
                  pw.Text(
                    '${bundle.dateFrom} s/d ${bundle.dateTo}',
                    style: baseStyle,
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          if (bundle.isSimulation)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(6),
              decoration: pw.BoxDecoration(
                color: PdfColors.amber100,
                border: pw.Border.all(color: PdfColors.amber800),
              ),
              child: pw.Text(
                'MODE SIMULASI (DEMO) - BUKAN LAPORAN KEUANGAN AKTUAL',
                textAlign: pw.TextAlign.center,
                style: boldStyle,
              ),
            )
          else
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(6),
              decoration: pw.BoxDecoration(
                color: PdfColors.teal50,
                border: pw.Border.all(color: PdfColors.teal700),
              ),
              child: pw.Text(
                'LAPORAN KEUANGAN AKTUAL',
                textAlign: pw.TextAlign.center,
                style: boldStyle,
              ),
            ),
          pw.SizedBox(height: 14),
          pw.Text('1. Ringkasan Laba Rugi', style: sectionStyle),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: boldStyle,
            cellStyle: baseStyle,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const <String>['Komponen', 'Nilai'],
            data: <List<String>>[
              <String>['Omzet (Penjualan Kotor)', _rp(pl.omzet)],
              <String>['Diskon', '-${_rp(pl.totalDiscount)}'],
              <String>['Retur Penjualan', '-${_rp(pl.salesReturns)}'],
              <String>['Penjualan Bersih', _rp(pl.netSales)],
              <String>['HPP Produk Terjual', '-${_rp(pl.totalHpp)}'],
              <String>[
                'Laba Kotor (${pl.grossProfitMargin.toStringAsFixed(1)}%)',
                _rp(pl.grossProfit),
              ],
              <String>['Pendapatan Lain', _rp(pl.otherIncome)],
              <String>['Biaya Operasional', '-${_rp(pl.operationalExpenses)}'],
              <String>['Beban Lain', '-${_rp(pl.otherExpenses)}'],
              <String>[
                'Laba Bersih (${pl.netProfitMargin.toStringAsFixed(1)}%)',
                _rp(pl.netProfit),
              ],
              <String>[
                'Pajak Pungutan (Terpisah dari Omzet/Laba)',
                _rp(pl.taxCollected),
              ],
              <String>['Jumlah Transaksi Sukses', '${pl.transactionCount}'],
              <String>['Total Item Terjual', '${pl.totalItemsSold}'],
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text('2. Ringkasan Kas & Modal', style: sectionStyle),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: boldStyle,
            cellStyle: baseStyle,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const <String>['Indikator', 'Nominal'],
            data: <List<String>>[
              <String>[
                'Kas Masuk Periode',
                _rp(bundle.cashFlowSummary.totalIn),
              ],
              <String>[
                'Kas Keluar Periode',
                _rp(bundle.cashFlowSummary.totalOut),
              ],
              <String>[
                'Saldo Kas Saat Ini',
                _rp(bundle.cashFlowSummary.currentBalance),
              ],
              if (!bundle.isSimulation) ...<List<String>>[
                <String>[
                  'Total Modal Disetor',
                  _rp(bundle.capitalSummary.totalPaidIn),
                ],
                <String>[
                  'Penarikan Pemilik',
                  _rp(bundle.capitalSummary.totalWithdrawals),
                ],
                <String>['Modal Bersih', _rp(bundle.capitalSummary.netCapital)],
              ],
            ],
          ),
          if (bundle.topProducts.isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 14),
            pw.Text('3. Produk Terlaris', style: sectionStyle),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: boldStyle,
              cellStyle: baseStyle,
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              headers: const <String>[
                'Produk',
                'Terjual',
                'Omzet',
                'HPP',
                'Laba Kotor',
              ],
              data: bundle.topProducts
                  .map(
                    (p) => <String>[
                      p.productName,
                      '${p.quantitySold} ${p.unit}',
                      _rp(p.totalRevenue),
                      _rp(p.totalHpp),
                      _rp(p.grossProfit),
                    ],
                  )
                  .toList(),
            ),
          ],
          if (bundle.expenseBreakdown.isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 14),
            pw.Text('4. Pengeluaran per Kategori', style: sectionStyle),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: boldStyle,
              cellStyle: baseStyle,
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              headers: const <String>['Kategori', 'Jumlah Catatan', 'Total'],
              data: bundle.expenseBreakdown
                  .map(
                    (e) => <String>[
                      e.categoryName,
                      '${e.entryCount}',
                      _rp(e.totalAmount),
                    ],
                  )
                  .toList(),
            ),
          ],
          if (bundle.stockItems.isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 14),
            pw.Text(
              '5. Ringkasan Stok (Nilai Persediaan: ${_rp(bundle.totalInventoryValue)})',
              style: sectionStyle,
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: boldStyle,
              cellStyle: baseStyle,
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              headers: const <String>[
                'Item',
                'Jenis',
                'Stok',
                'Nilai',
                'Status',
              ],
              data: bundle.stockItems
                  .map(
                    (s) => <String>[
                      s.name,
                      s.itemType == 'INGREDIENT' ? 'Bahan Baku' : 'Produk',
                      s.formattedStock,
                      _rp(s.inventoryValueRp),
                      s.isOutOfStock
                          ? 'Habis'
                          : s.isLowStock
                          ? 'Menipis'
                          : 'Aman',
                    ],
                  )
                  .toList(),
            ),
          ],
          pw.SizedBox(height: 12),
          pw.Text(
            'Dicetak offline oleh UsahaFlow pada ${DateFormatter.formatDateTime(DateTime.now())}',
            style: baseStyle,
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Menghasilkan file Excel (.xlsx) multi-sheet: Ringkasan, Penjualan_Harian,
  /// Produk_Terlaris, Pengeluaran, dan Stok.
  Uint8List buildExcelBytes({
    required ReportBundle bundle,
    required BusinessProfile? businessProfile,
  }) {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Ringkasan');

    final summarySheet = excel['Ringkasan'];
    final pl = bundle.profitLoss;
    summarySheet.appendRow(<CellValue>[
      TextCellValue('Usaha'),
      TextCellValue(businessProfile?.businessName ?? AppConstants.appName),
    ]);
    summarySheet.appendRow(<CellValue>[
      TextCellValue('Mode'),
      TextCellValue(bundle.isSimulation ? 'SIMULASI (DEMO)' : 'AKTUAL'),
    ]);
    summarySheet.appendRow(<CellValue>[
      TextCellValue('Periode'),
      TextCellValue(
        '${bundle.periodLabel} (${bundle.dateFrom} - ${bundle.dateTo})',
      ),
    ]);
    summarySheet.appendRow(<CellValue>[TextCellValue('')]);
    summarySheet.appendRow(<CellValue>[
      TextCellValue('Komponen'),
      TextCellValue('Nilai (Rp)'),
    ]);
    final summaryRows = <(String, int)>[
      ('Omzet', pl.omzet),
      ('Diskon', pl.totalDiscount),
      ('Retur Penjualan', pl.salesReturns),
      ('Penjualan Bersih', pl.netSales),
      ('HPP Produk Terjual', pl.totalHpp),
      ('Laba Kotor', pl.grossProfit),
      ('Pendapatan Lain', pl.otherIncome),
      ('Biaya Operasional', pl.operationalExpenses),
      ('Beban Lain', pl.otherExpenses),
      ('Laba Bersih', pl.netProfit),
      ('Pajak Pungutan (Terpisah)', pl.taxCollected),
      ('Saldo Kas Saat Ini', bundle.cashFlowSummary.currentBalance),
      ('Modal Bersih', bundle.capitalSummary.netCapital),
      ('Nilai Persediaan', bundle.totalInventoryValue),
    ];
    for (final (label, val) in summaryRows) {
      summarySheet.appendRow(<CellValue>[
        TextCellValue(label),
        IntCellValue(val),
      ]);
    }

    final dailySheet = excel['Penjualan_Harian'];
    dailySheet.appendRow(<CellValue>[
      TextCellValue('Tanggal'),
      TextCellValue('Transaksi'),
      TextCellValue('Omzet'),
      TextCellValue('Penjualan Bersih'),
      TextCellValue('HPP'),
      TextCellValue('Laba Kotor'),
      TextCellValue('Pengeluaran'),
      TextCellValue('Laba Bersih'),
    ]);
    for (final d in bundle.dailySeries) {
      dailySheet.appendRow(<CellValue>[
        TextCellValue(d.dateIso),
        IntCellValue(d.transactionCount),
        IntCellValue(d.omzet),
        IntCellValue(d.netSales),
        IntCellValue(d.totalHpp),
        IntCellValue(d.grossProfit),
        IntCellValue(d.expenses),
        IntCellValue(d.netProfit),
      ]);
    }

    final prodSheet = excel['Produk_Terlaris'];
    prodSheet.appendRow(<CellValue>[
      TextCellValue('Produk'),
      TextCellValue('Satuan'),
      TextCellValue('Qty Terjual'),
      TextCellValue('Omzet'),
      TextCellValue('HPP'),
      TextCellValue('Laba Kotor'),
    ]);
    for (final item in bundle.topProducts) {
      prodSheet.appendRow(<CellValue>[
        TextCellValue(item.productName),
        TextCellValue(item.unit),
        IntCellValue(item.quantitySold),
        IntCellValue(item.totalRevenue),
        IntCellValue(item.totalHpp),
        IntCellValue(item.grossProfit),
      ]);
    }

    final expSheet = excel['Pengeluaran'];
    expSheet.appendRow(<CellValue>[
      TextCellValue('Kategori'),
      TextCellValue('Jumlah Catatan'),
      TextCellValue('Total (Rp)'),
    ]);
    for (final e in bundle.expenseBreakdown) {
      expSheet.appendRow(<CellValue>[
        TextCellValue(e.categoryName),
        IntCellValue(e.entryCount),
        IntCellValue(e.totalAmount),
      ]);
    }

    final stockSheet = excel['Stok'];
    stockSheet.appendRow(<CellValue>[
      TextCellValue('Nama Item'),
      TextCellValue('Jenis'),
      TextCellValue('Stok'),
      TextCellValue('Nilai Persediaan (Rp)'),
      TextCellValue('Status'),
    ]);
    for (final s in bundle.stockItems) {
      stockSheet.appendRow(<CellValue>[
        TextCellValue(s.name),
        TextCellValue(s.itemType),
        TextCellValue(s.formattedStock),
        IntCellValue(s.inventoryValueRp),
        TextCellValue(
          s.isOutOfStock
              ? 'Habis'
              : s.isLowStock
              ? 'Menipis'
              : 'Aman',
        ),
      ]);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Gagal membuat file Excel.');
    }
    return Uint8List.fromList(encoded);
  }

  /// Menghasilkan isi CSV lengkap berstandar RFC-4180.
  String buildCsvContent({
    required ReportBundle bundle,
    required BusinessProfile? businessProfile,
  }) {
    final buf = StringBuffer();
    final pl = bundle.profitLoss;

    void writeRow(List<Object?> cells) {
      buf.writeln(cells.map((c) => _escapeCsv('${c ?? ''}')).join(','));
    }

    writeRow(<Object?>['LAPORAN USAHAFLOW']);
    writeRow(<Object?>[
      'Usaha',
      businessProfile?.businessName ?? AppConstants.appName,
    ]);
    writeRow(<Object?>[
      'Mode',
      bundle.isSimulation ? 'SIMULASI (DEMO)' : 'AKTUAL',
    ]);
    writeRow(<Object?>[
      'Periode',
      '${bundle.periodLabel} (${bundle.dateFrom} s/d ${bundle.dateTo})',
    ]);
    buf.writeln();

    writeRow(<Object?>['RINGKASAN LABA RUGI & KAS', 'Nilai']);
    writeRow(<Object?>['Omzet', pl.omzet]);
    writeRow(<Object?>['Diskon', pl.totalDiscount]);
    writeRow(<Object?>['Retur Penjualan', pl.salesReturns]);
    writeRow(<Object?>['Penjualan Bersih', pl.netSales]);
    writeRow(<Object?>['HPP Terjual', pl.totalHpp]);
    writeRow(<Object?>['Laba Kotor', pl.grossProfit]);
    writeRow(<Object?>['Pendapatan Lain', pl.otherIncome]);
    writeRow(<Object?>['Biaya Operasional', pl.operationalExpenses]);
    writeRow(<Object?>['Beban Lain', pl.otherExpenses]);
    writeRow(<Object?>['Laba Bersih', pl.netProfit]);
    writeRow(<Object?>['Pajak Pungutan (Terpisah)', pl.taxCollected]);
    writeRow(<Object?>[
      'Saldo Kas Saat Ini',
      bundle.cashFlowSummary.currentBalance,
    ]);
    writeRow(<Object?>['Modal Bersih', bundle.capitalSummary.netCapital]);
    buf.writeln();

    writeRow(<Object?>[
      'PENJUALAN HARIAN',
      'Transaksi',
      'Omzet',
      'Penjualan Bersih',
      'HPP',
      'Laba Kotor',
      'Pengeluaran',
      'Laba Bersih',
    ]);
    for (final d in bundle.dailySeries) {
      writeRow(<Object?>[
        d.dateIso,
        d.transactionCount,
        d.omzet,
        d.netSales,
        d.totalHpp,
        d.grossProfit,
        d.expenses,
        d.netProfit,
      ]);
    }
    buf.writeln();

    writeRow(<Object?>[
      'PRODUK TERLARIS',
      'Satuan',
      'Qty Terjual',
      'Omzet',
      'HPP',
      'Laba Kotor',
    ]);
    for (final item in bundle.topProducts) {
      writeRow(<Object?>[
        item.productName,
        item.unit,
        item.quantitySold,
        item.totalRevenue,
        item.totalHpp,
        item.grossProfit,
      ]);
    }
    buf.writeln();

    writeRow(<Object?>['PENGELUARAN PER KATEGORI', 'Jumlah Catatan', 'Total']);
    for (final e in bundle.expenseBreakdown) {
      writeRow(<Object?>[e.categoryName, e.entryCount, e.totalAmount]);
    }
    buf.writeln();

    writeRow(<Object?>[
      'STOK',
      'Jenis',
      'Jumlah',
      'Nilai Persediaan',
      'Status',
    ]);
    for (final s in bundle.stockItems) {
      writeRow(<Object?>[
        s.name,
        s.itemType,
        s.formattedStock,
        s.inventoryValueRp,
        s.isOutOfStock
            ? 'Habis'
            : s.isLowStock
            ? 'Menipis'
            : 'Aman',
      ]);
    }

    return buf.toString();
  }

  /// Mengekspor laporan ke file lokal di direktori `exports`.
  Future<File> exportToFile({
    required ReportExportFormat format,
    required ReportBundle bundle,
    required BusinessProfile? businessProfile,
    Directory? targetDirectory,
  }) async {
    final baseDir = targetDirectory ?? await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(baseDir.path, 'exports'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }

    final modeTag = bundle.isSimulation ? 'simulasi' : 'aktual';
    final ext = switch (format) {
      ReportExportFormat.pdf => 'pdf',
      ReportExportFormat.excel => 'xlsx',
      ReportExportFormat.csv => 'csv',
    };
    final filename =
        'laporan_usahaflow_${modeTag}_${bundle.dateFrom}_${bundle.dateTo}.$ext';
    final file = File(p.join(exportDir.path, filename));

    switch (format) {
      case ReportExportFormat.pdf:
        final bytes = await buildPdfBytes(
          bundle: bundle,
          businessProfile: businessProfile,
        );
        await file.writeAsBytes(bytes, flush: true);
      case ReportExportFormat.excel:
        final bytes = buildExcelBytes(
          bundle: bundle,
          businessProfile: businessProfile,
        );
        await file.writeAsBytes(bytes, flush: true);
      case ReportExportFormat.csv:
        final content = buildCsvContent(
          bundle: bundle,
          businessProfile: businessProfile,
        );
        await file.writeAsBytes(utf8.encode(content), flush: true);
    }
    return file;
  }

  Future<void> shareExportedFile(File file, {required String label}) async {
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[XFile(file.path)], text: label),
    );
  }

  static String _rp(int amount) => CurrencyFormatter.format(amount);

  static String _escapeCsv(String value) {
    final needsQuotes =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
