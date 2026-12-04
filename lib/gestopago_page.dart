
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CatalogoProducto {
  final int idProducto;
  final int idServicio;
  final String servicio;
  final String producto;
  final double precio;
  final bool hasDigitoVerificador;
  final String legend;

  CatalogoProducto({
    required this.idProducto,
    required this.idServicio,
    required this.servicio,
    required this.producto,
    required this.precio,
    required this.hasDigitoVerificador,
    required this.legend,
  });

  factory CatalogoProducto.fromJson(Map<String, dynamic> json) {
    return CatalogoProducto(
      idProducto: int.tryParse('${json['idProducto']}') ?? 0,
      idServicio: int.tryParse('${json['idServicio']}') ?? 0,
      servicio: json['servicio']?.toString() ?? 'Otros servicios',
      producto: json['producto']?.toString() ?? 'Producto sin nombre',
      precio: double.tryParse('${json['precio']}') ?? 0.0,
      hasDigitoVerificador:
          json['hasDigitoVerificador'] == true,
      legend: json['legend']?.toString() ?? '',
    );
  }
}

class GestoPagoPage extends StatefulWidget {
  const GestoPagoPage({super.key});

  @override
  State<GestoPagoPage> createState() => _GestoPagoPageState();
}

class _GestoPagoPageState extends State<GestoPagoPage> {
  late Future<List<CatalogoProducto>> _productosFuture;

  final TextEditingController _busquedaController =
      TextEditingController();

  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _productosFuture = _cargarProductosLocales();
  }

  // Carga el catálogo desde el JSON incluido en la aplicación.
  Future<List<CatalogoProducto>> _cargarProductosLocales() async {
    final contenido = await rootBundle.loadString(
      'assets/catalogo_local_parcial.json',
    );

    final Map<String, dynamic> datos =
        jsonDecode(contenido) as Map<String, dynamic>;

    final snapshot = datos['snapshot'] as Map<String, dynamic>;

    final lista = snapshot['products'] as List<dynamic>;

    return lista
        .map(
          (producto) => CatalogoProducto.fromJson(
            producto as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  void _actualizarCatalogo() {
    setState(() {
      _productosFuture = _cargarProductosLocales();
    });
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  String _normalizar(String texto) {
    return texto.trim().toLowerCase();
  }

  // Agrupa los productos por servicio.
  Map<String, List<CatalogoProducto>> _agruparPorServicio(
    List<CatalogoProducto> productos,
  ) {
    final Map<String, List<CatalogoProducto>> grupos = {};

    for (final producto in productos) {
      final categoria = producto.servicio.trim().isEmpty
          ? 'Otros servicios'
          : producto.servicio.trim();

      grupos.putIfAbsent(categoria, () => []);
      grupos[categoria]!.add(producto);
    }

    return grupos;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recargas y servicios'),
        actions: [
          IconButton(
            tooltip: 'Recargar catálogo local',
            icon: const Icon(Icons.refresh),
            onPressed: _actualizarCatalogo,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _busquedaController,
              decoration: InputDecoration(
                labelText: 'Buscar productos o servicios',
                hintText: 'Ej. recarga, telefonía...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busqueda.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _busquedaController.clear();
                          setState(() {
                            _busqueda = '';
                          });
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (valor) {
                setState(() {
                  _busqueda = _normalizar(valor);
                });
              },
            ),
          ),

          Expanded(
            child: FutureBuilder<List<CatalogoProducto>>(
              future: _productosFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No se pudo cargar el catálogo local.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _actualizarCatalogo,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Intentar de nuevo'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final productos = snapshot.data ?? [];

                final filtrados = productos.where((producto) {
                  return _normalizar(producto.producto)
                          .contains(_busqueda) ||
                      _normalizar(producto.servicio)
                          .contains(_busqueda) ||
                      producto.idProducto
                          .toString()
                          .contains(_busqueda);
                }).toList();

                if (filtrados.isEmpty) {
                  return Center(
                    child: Text(
                      productos.isEmpty
                          ? 'No hay productos disponibles.'
                          : 'No se encontraron resultados.',
                    ),
                  );
                }

                final grupos = _agruparPorServicio(filtrados);
                final categorias = grupos.keys.toList()..sort();

                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Text(
                        '${filtrados.length} productos disponibles',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),

                    for (final categoria in categorias) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          4,
                          16,
                          4,
                          8,
                        ),
                        child: Text(
                          categoria,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),

                      for (final producto in grupos[categoria]!)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(12),

                            leading: Container(
                              width: 55,
                              height: 55,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.phone_android,
                                size: 32,
                              ),
                            ),

                            title: Text(
                              producto.producto,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                'Servicio: ${producto.servicio}\n'
                                'ID: ${producto.idProducto}',
                              ),
                            ),

                            isThreeLine: true,

                            trailing: Text(
                              '\$${producto.precio.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            onTap: () {
                              showDialog<void>(
                                context: context,
                                builder: (dialogContext) {
                                  return AlertDialog(
                                    title: Text(producto.producto),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Center(
                                            child: Icon(
                                              Icons.phone_android,
                                              size: 64,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            'Servicio: ${producto.servicio}',
                                          ),
                                          Text(
                                            'ID del producto: ${producto.idProducto}',
                                          ),
                                          Text(
                                            'ID del servicio: ${producto.idServicio}',
                                          ),
                                          Text(
                                            'Precio: \$${producto.precio.toStringAsFixed(2)}',
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Requiere dígito verificador: '
                                            '${producto.hasDigitoVerificador ? "Sí" : "No"}',
                                          ),
                                          if (producto.legend.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            const Text(
                                              'Información del servicio:',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(producto.legend),
                                          ],
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(dialogContext);
                                        },
                                        child: const Text('Cerrar'),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
