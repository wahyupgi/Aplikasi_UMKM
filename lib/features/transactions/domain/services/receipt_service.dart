import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../onboarding/domain/entities/business_profile.dart';
import '../entities/transaction_entities.dart';

/// Layanan pembuatan struk PDF dan berbagi struk digital (tanpa menampilkan HPP/laba).
class ReceiptService {
  const ReceiptService();

  Future<Uint8List> buildReceiptPdf({
    required TransactionDetailEntity detail,
    required BusinessProfile? businessProfile,
  }) async {
    final doc = pw.Document();
    final txn = detail.transaction;
    final payment = detail.payment;
    final createdLocal =
        DateTime.tryParse(txn.createdAt)?.toLocal() ?? DateTime.now();
    final businessName = (businessProfile?.businessName ?? AppConstants.appName)
        .toUpperCase();

    final baseStyle = pw.TextStyle(font: pw.Font.courier(), fontSize: 9);
    final boldStyle = pw.TextStyle(font: pw.Font.courierBold(), fontSize: 9);
    final titleStyle = pw.TextStyle(font: pw.Font.courierBold(), fontSize: 12);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: <pw.Widget>[
              if (txn.isSimulation) ...<pw.Widget>[
                pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
                  child: pw.Text(
                    'SIMULASI - BUKAN BUKTI PEMBAYARAN',
                    textAlign: pw.TextAlign.center,
                    style: boldStyle,
                  ),
                ),
                pw.SizedBox(height: 6),
              ],
              pw.Text(
                businessName,
                textAlign: pw.TextAlign.center,
                style: titleStyle,
              ),
              pw.Text(
                'UsahaFlow Mobile POS',
                textAlign: pw.TextAlign.center,
                style: baseStyle,
              ),
              if (businessProfile?.address != null)
                pw.Text(
                  businessProfile!.address!,
                  textAlign: pw.TextAlign.center,
                  style: baseStyle,
                ),
              if (businessProfile?.phone != null)
                pw.Text(
                  'Telp: ${businessProfile!.phone!}',
                  textAlign: pw.TextAlign.center,
                  style: baseStyle,
                ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.Text(txn.transactionNumber, style: boldStyle),
              pw.Text(
                DateFormatter.formatDateTime(createdLocal),
                style: baseStyle,
              ),
              if (txn.customerName != null)
                pw.Text('Pelanggan: ${txn.customerName}', style: baseStyle),
              if (txn.tableNumber != null)
                pw.Text('Meja: ${txn.tableNumber}', style: baseStyle),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              ...detail.items.map((item) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Expanded(
                        child: pw.Text(
                          '${item.productNameSnapshot} x${item.quantity}',
                          style: baseStyle,
                        ),
                      ),
                      pw.Text(
                        CurrencyFormatter.format(item.lineSubtotal),
                        style: baseStyle,
                      ),
                    ],
                  ),
                );
              }),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              _pdfRow(
                'Subtotal',
                CurrencyFormatter.format(txn.subtotal),
                baseStyle,
              ),
              if (txn.discountAmount > 0)
                _pdfRow(
                  'Diskon',
                  '-${CurrencyFormatter.format(txn.discountAmount)}',
                  baseStyle,
                ),
              if (txn.taxEnabled)
                _pdfRow(
                  txn.taxDisplayLabel,
                  CurrencyFormatter.format(txn.taxAmount),
                  baseStyle,
                ),
              _pdfRow(
                'TOTAL',
                CurrencyFormatter.format(txn.grandTotal),
                boldStyle,
              ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              _pdfRow(
                'Pembayaran',
                txn.paymentMethod == AppConstants.paymentMethodCash
                    ? 'CASH'
                    : 'QRIS SIMULASI',
                baseStyle,
              ),
              if (txn.paymentMethod == AppConstants.paymentMethodCash &&
                  payment != null) ...<pw.Widget>[
                _pdfRow(
                  'Tunai',
                  CurrencyFormatter.format(payment.amountReceived),
                  baseStyle,
                ),
                _pdfRow(
                  'Kembalian',
                  CurrencyFormatter.format(payment.changeAmount),
                  baseStyle,
                ),
              ],
              if (txn.paymentStatus == AppConstants.statusVoided ||
                  txn.paymentStatus ==
                      AppConstants.statusReturned) ...<pw.Widget>[
                pw.SizedBox(height: 4),
                pw.Text(
                  'STATUS: ${txn.paymentStatus}',
                  textAlign: pw.TextAlign.center,
                  style: boldStyle,
                ),
              ],
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.SizedBox(height: 4),
              pw.Text(
                'Terima Kasih',
                textAlign: pw.TextAlign.center,
                style: boldStyle,
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  Future<File> saveReceiptPdfToTemp({
    required TransactionDetailEntity detail,
    required BusinessProfile? businessProfile,
  }) async {
    final bytes = await buildReceiptPdf(
      detail: detail,
      businessProfile: businessProfile,
    );
    final tempDir = await getTemporaryDirectory();
    final file = File(
      p.join(tempDir.path, 'struk_${detail.transaction.transactionNumber}.pdf'),
    );
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> shareReceiptPdf({
    required TransactionDetailEntity detail,
    required BusinessProfile? businessProfile,
  }) async {
    final file = await saveReceiptPdfToTemp(
      detail: detail,
      businessProfile: businessProfile,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path)],
        text: 'Struk transaksi ${detail.transaction.transactionNumber}',
      ),
    );
  }

  static pw.Widget _pdfRow(String label, String value, pw.TextStyle style) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }
}
