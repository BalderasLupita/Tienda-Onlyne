import 'package:flutter/material.dart';
import 'services/gestopago_service.dart';

class GestoPagoPage extends StatefulWidget {
  const GestoPagoPage({super.key});

  @override
  State<GestoPagoPage> createState() => _GestoPagoPageState();
}

class _GestoPagoPageState extends State<GestoPagoPage> {
  late Future<List<GestoPagoProducto>> _productosFuture;
  final TextEditingController _busquedaController = TextEditingController();
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _cargarProductos();
  }

  void _cargarProductos() {
    setState(() {
      _productosFuture = GestoPagoService.getProductos();
    });
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  String _normalizar(String texto) => texto.trim().toLowerCase();

  /// Construye la URL del logo del servicio utilizando el ID correspondiente.
  /// (Asegúrate de cambiar `producto.idServicio` si tu modelo usa otro nombre para el ID de servicio).
  String _urlLogo(GestoPagoProducto producto) {
    return 'https://gestopago.portalventas.net/'
        'sistema/images/gestopago/servicios/'
        '${producto.idServicio}.png';
  }

  /// Agrupa la lista de productos por el nombre del servicio o categoría.
  Map<String, List<GestoPagoProducto>> _agruparPorServicio(
    List<GestoPagoProducto> productos,
  ) {
    final Map<String, List<GestoPagoProducto>> grupos = {};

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
        title: const Text('Recargas GestoPago'),
        actions: [
          IconButton(
            tooltip: 'Actualizar catálogo',
            icon: const Icon(Icons.refresh),
            onPressed: _cargarProductos,
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de Búsqueda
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
                          setState(() => _busqueda = '');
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
          
          // Contenido Principal con FutureBuilder
          Expanded(
            child: FutureBuilder<List<GestoPagoProducto>>(
              future: _productosFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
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
                          const Icon(Icons.cloud_off, size: 48),
                          const SizedBox(height: 12),
                          const Text(
                            'No se pudo cargar el catálogo.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _cargarProductos,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Intentar de nuevo'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final productos = snapshot.data ?? [];

                // Filtrar según el texto de búsqueda
                final filtrados = productos.where((producto) {
                  return _normalizar(producto.producto).contains(_busqueda) ||
                      _normalizar(producto.servicio).contains(_busqueda) ||
                      producto.idProducto.toString().contains(_busqueda);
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
                        '${filtrados.length} servicios disponibles',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    for (final categoria in categorias) ...[
                      // Título de la Categoría
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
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
                      // Elementos de la Categoría
                      for (final producto in grupos[categoria]!)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(12),
                            // Imagen del Servicio
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 60,
                                height: 60,
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                padding: const EdgeInsets.all(4),
                                child: Image.network(
                                  _urlLogo(producto),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.phone_android,
                                    size: 36,
                                  ),
                                ),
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
                              // Diálogo Detallado al hacer clic (Estilo diseño de referencia)
                              showDialog<void>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: Text(producto.producto),
                                  content: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Center(
                                          child: Image.network(
                                            _urlLogo(producto),
                                            width: 100,
                                            height: 100,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.phone_android,
                                              size: 64,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text('Servicio: ${producto.servicio}'),
                                        Text('ID: ${producto.idProducto}'),
                                        Text(
                                          'Precio: \$${producto.precio.toStringAsFixed(2)}',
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
                                      onPressed: () =>
                                          Navigator.pop(dialogContext),
                                      child: const Text('Cerrar'),
                                    ),
                                  ],
                                ),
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