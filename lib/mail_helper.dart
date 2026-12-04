
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class MailHelper {
  // Dirección del servidor Node.js.
  // En Flutter Web utiliza localhost.
  // En el emulador Android utiliza 10.0.2.2.
  static String get _apiUrl {
    if (kIsWeb) {
      return 'https://mi-tiendita-svrw.onrender.com/api/enviar-correo';
    }

    return 'http://10.0.2.2:3000/api/enviar-correo';
  }

  // Evitar que los nombres de productos rompan el HTML.
  static String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  // Enviar correo a través del servidor Node.js.
  static Future<bool> sendEmail({
    required String recipientEmail,
    required String subject,
    String? bodyHtml,
    String? bodyText,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'recipientEmail': recipientEmail,
              'subject': subject,
              'html': bodyHtml,
              'text': bodyText,
            }),
          )
          .timeout(const Duration(seconds: 30));

      final Map<String, dynamic> result =
          jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 &&
          result['success'] == true) {
        debugPrint('Correo enviado correctamente.');
        return true;
      }

      debugPrint(
        'Error del servidor: ${result['error'] ?? response.body}',
      );

      return false;
    } catch (e) {
      debugPrint('Error al conectar con el servidor de correo: $e');
      return false;
    }
  }

  // Resumen sencillo de compra.
  static Future<bool> sendOrderSummaryEmail({
    required String toEmail,
    required List<Map<String, dynamic>> cartItems,
    required double total,
  }) async {
    final transactionId =
        DateTime.now().millisecondsSinceEpoch.toString();

    return sendPurchaseSummaryEmail(
      toEmail,
      cartItems,
      total,
      transactionId,
      DateTime.now(),
      {},
    );
  }

  // Resumen completo de compra.
  static Future<bool> sendPurchaseSummaryEmail(
    String recipientEmail,
    List<Map<String, dynamic>> items,
    double totalAmount,
    String transactionId,
    DateTime date,
    Map<String, dynamic> userDetails,
  ) async {
    final dateFormatted =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';

    final rows = StringBuffer();
    final plainRows = StringBuffer();

    for (final item in items) {
      final title = (item['nombre_product'] ??
              item['title'] ??
              item['nombre'] ??
              'Producto')
          .toString();

      final quantity =
          ((item['cantidad'] ?? item['quantity'] ?? 1) as num)
              .toInt();

      final price =
          ((item['precio'] ?? item['unitPrice'] ?? 0) as num)
              .toDouble();

      final itemTotal = price * quantity;
      final safeTitle = _escapeHtml(title);

      rows.write('''
        <tr>
          <td style="padding:8px;border:1px solid #ddd;">$safeTitle</td>
          <td style="padding:8px;border:1px solid #ddd;text-align:center;">$quantity</td>
          <td style="padding:8px;border:1px solid #ddd;text-align:right;">\$${price.toStringAsFixed(2)} MXN</td>
          <td style="padding:8px;border:1px solid #ddd;text-align:right;">\$${itemTotal.toStringAsFixed(2)} MXN</td>
        </tr>
      ''');

      plainRows.write(
        '$title | Cantidad: $quantity | '
        'Precio: \$${price.toStringAsFixed(2)} MXN | '
        'Subtotal: \$${itemTotal.toStringAsFixed(2)} MXN\n',
      );
    }

    final htmlBody = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
</head>
<body style="font-family:Arial,sans-serif;">
  <h2>Resumen de tu compra</h2>
  <p><strong>Folio:</strong> #TRX-$transactionId</p>
  <p><strong>Fecha:</strong> $dateFormatted</p>

  <table style="border-collapse:collapse;width:100%;">
    <thead>
      <tr>
        <th style="padding:8px;border:1px solid #ddd;">Producto</th>
        <th style="padding:8px;border:1px solid #ddd;">Cantidad</th>
        <th style="padding:8px;border:1px solid #ddd;">Precio</th>
        <th style="padding:8px;border:1px solid #ddd;">Subtotal</th>
      </tr>
    </thead>
    <tbody>
      $rows
    </tbody>
  </table>

  <h3 style="text-align:right;">
    Total: \$${totalAmount.toStringAsFixed(2)} MXN
  </h3>

  <p>Gracias por tu compra.</p>
</body>
</html>
''';

    final textBody = '''
RESUMEN DE TU COMPRA

Folio: #TRX-$transactionId
Fecha: $dateFormatted

$plainRows
TOTAL: \$${totalAmount.toStringAsFixed(2)} MXN

Gracias por tu compra.
''';

    return sendEmail(
      recipientEmail: recipientEmail,
      subject: 'Resumen de tu compra - #TRX-$transactionId',
      bodyHtml: htmlBody,
      bodyText: textBody,
    );
  }
}
