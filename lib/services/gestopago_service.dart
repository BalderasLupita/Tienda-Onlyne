
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class GestoPagoProducto {
  final String servicio;
  final String producto;
  final int idProducto;
  final int idServicio;
  final double precio;
  final String legend;
  final bool hasDigitoVerificador;

  GestoPagoProducto({
    required this.servicio,
    required this.producto,
    required this.idProducto,
    required this.idServicio,
    required this.precio,
    required this.legend,
    required this.hasDigitoVerificador,
  });

  factory GestoPagoProducto.fromJson(Map<String, dynamic> json) {
    return GestoPagoProducto(
      servicio: json['servicio']?.toString() ?? '',
      producto: json['producto']?.toString() ?? '',
      idProducto: int.tryParse(
            json['idProducto']?.toString() ?? '',
          ) ??
          0,
      idServicio: int.tryParse(
            json['idServicio']?.toString() ?? '',
          ) ??
          0,
      precio: double.tryParse(
            json['precio']?.toString() ?? '',
          ) ??
          0.0,
      legend: json['legend']?.toString() ?? '',
      hasDigitoVerificador:
          json['hasDigitoVerificador'] == true,
    );
  }
}

class GestoPagoService {
  // Render para Flutter Web.
  // Servidor local para Android durante el desarrollo.
  static String get _baseUrl {
    if (kIsWeb) {
      return 'https://mi-tiendita-svrw.onrender.com';
    }

    return 'http://10.0.2.2:3000';
  }

  static Future<List<GestoPagoProducto>> getProductos() async {
    final uri = Uri.parse('$_baseUrl/api/productos');

    final response = await http.get(uri).timeout(
      const Duration(seconds: 30),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Error al consultar productos: HTTP ${response.statusCode}',
      );
    }

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    if (data['success'] != true) {
      throw Exception(
        data['mensaje']?.toString() ??
            'GestoPago no pudo obtener los productos',
      );
    }

    final List<dynamic> lista =
        data['productos'] as List<dynamic>? ?? [];

    return lista
        .map(
          (item) => GestoPagoProducto.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }
}
