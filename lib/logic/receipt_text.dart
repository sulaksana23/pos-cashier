import '../data/sale.dart';
import 'money.dart';

/// The receipt as plain text, to send by chat.
String receiptText(Receipt receipt, DateTime soldAt) => [
  ...receipt.store,
  '',
  receipt.number,
  '${tanggalJam(soldAt)}, ${receipt.cashier}',
  if (receipt.order.isNotEmpty) receipt.order,
  '',
  for (final line in receipt.lines) ...[
    line.name,
    if (line.detail.isNotEmpty) '  ${line.detail}',
    '  ${line.qty} x ${rupiah(line.price)} = ${rupiah(line.qty * line.price)}',
    if (line.discount > 0) '  Diskon ${rupiah(-line.discount)}',
  ],
  '',
  'Subtotal: ${rupiah(receipt.subtotal)}',
  if (receipt.discount > 0) 'Diskon: ${rupiah(-receipt.discount)}',
  if (receipt.tax > 0) 'Pajak: ${rupiah(receipt.tax)}',
  'Total: ${rupiah(receipt.total)}',
  '${receipt.method}: ${rupiah(receipt.paid)}',
  if (receipt.change > 0) 'Kembalian: ${rupiah(receipt.change)}',
  '',
  'Terima kasih.',
].join('\n');
