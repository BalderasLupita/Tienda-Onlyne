import 'package:flutter/foundation.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

class MailHelper {
  // Correo emisor corregido (se removió la 'R' final)
  static const String _username = 'ledesmajahir948@gmail.com';

  // Pon aquí tu contraseña de aplicación de 16 caracteres de Google
  static const String _password = String.fromEnvironment(
    'GMAIL_APP_PASSWORD',
    defaultValue: 'obby tlwg tlhd sigt', // <-- REEMPLAZA ESTO CON TUS 16 LETRAS DE GOOGLE
  );

  static Future<bool> sendEmail({
    required String recipientEmail,
    required String subject,
    String? bodyHtml,
    String? bodyText,
  }) async {
    if (_username == 'TU_CORREO_GMAIL' ||
        _password == 'REEMPLAZA_CON_TU_APP_PASSWORD' ||
        _password == 'abcd efgh ijkl mnop') {
      debugPrint('Configura tu correo Gmail y tu App Password.');
      return false;
    }

    // Usamos el helper de Gmail directo de la librería mailer
    final smtpServer = gmail(_username, _password);

    final message = Message()
      ..from = const Address(_username, 'Mi Tiendita')
      ..recipients.add(recipientEmail)
      ..subject = subject;

    if (bodyHtml != null && bodyHtml.isNotEmpty) {
      message.html = bodyHtml;
    }

    if (bodyText != null && bodyText.isNotEmpty) {
      message.text = bodyText;
    }

    try {
      final sendReport = await send(message, smtpServer);
      debugPrint('Correo enviado exitosamente: $sendReport');
      return true;
    } catch (e) {
      debugPrint('Error al enviar correo: $e');
      return false;
    }
  }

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

      rows.write('''
        <tr>
          <td style="padding:8px;border:1px solid #ddd;">$title</td>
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