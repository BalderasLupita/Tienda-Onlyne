
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_paypal_payment_plus/flutter_paypal_payment_plus.dart';

import 'sqlhelper.dart';
import 'mail_helper.dart';
import 'login_page.dart';
import 'ubicacion_page.dart';
import 'gestopago_page.dart';

class ProductosOnlineScreen extends StatefulWidget {
  final Function(List<Map<String, dynamic>>) updateCart;
  final VoidCallback? onToggleTheme;

  const ProductosOnlineScreen({
    super.key,
    required this.updateCart,
    this.onToggleTheme,
  });

  @override
  State<ProductosOnlineScreen> createState() =>
      _ProductosOnlineScreenState();
}

class _ProductosOnlineScreenState extends State<ProductosOnlineScreen> {
  // ============================================================
  // CREDENCIALES PAYPAL
  // ============================================================

  static const String _paypalClientId =
      'BAAR2Qy6fO6EtqPZwYlHJLnWLUnfPIzlaMbIhIMPdi_fR0QNT_y70c1xvhGjXeTuJQ-3vTmsyk8_uvDRxw';

  // IMPORTANTE:
  // No publiques el Secret Key en una aplicación de producción.
  // Las operaciones que necesitan el secreto deben realizarse
  // desde un servidor seguro.
  static const String _paypalSecretKey =
      'ED_mu994A2cPyyDPaCSN03otEJL3eSTC8f9GKgAp0esUzVUOQYKurwq8yhb0rUZD21CZEhx8BmHoScNZ';

  // ============================================================
  // CARRITO Y PRODUCTOS
  // ============================================================

  List<Map<String, dynamic>> _cart = [];
  List<Map<String, dynamic>> _productosDisponibles = [];

  bool _isLoadingProducts = true;
  bool _procesandoCompra = false;
  double _total = 0.0;

  // ============================================================
  // DATOS DEL PERFIL
  // ============================================================

  String _nombre = '';
  String _apellidoPaterno = '';
  String _apellidoMaterno = '';
  String _correo = '';

  // ============================================================
  // INICIO
  // ============================================================

  @override
  void initState() {
    super.initState();

    _cargarProductos();
    _cargarCarritoGuardado();
    _cargarPerfil();
  }

  // ============================================================
  // CARGAR PRODUCTOS
  // ============================================================

  Future<void> _cargarProductos() async {
    if (mounted) {
      setState(() {
        _isLoadingProducts = true;
      });
    }

    try {
      final data = await SQLHelper.getProducts();

      if (mounted) {
        setState(() {
          _productosDisponibles =
              List<Map<String, dynamic>>.from(data);
          _isLoadingProducts = false;
        });
      }
    } catch (e) {
      debugPrint('Error al cargar productos de SQLite: $e');

      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
        });
      }
    }
  }

  // ============================================================
  // CARGAR CARRITO
  // ============================================================

  Future<void> _cargarCarritoGuardado() async {
    final prefs = await SharedPreferences.getInstance();

    String? cartString = prefs.getString('user_cart');

    if (cartString != null && cartString.isNotEmpty) {
      try {
        List<dynamic> decoded = jsonDecode(cartString);

        if (mounted) {
          setState(() {
            _cart = List<Map<String, dynamic>>.from(decoded);
            _recalcularTotal();
          });
        }
      } catch (e) {
        debugPrint('Error al cargar carrito: $e');
      }
    }
  }

  // ============================================================
  // CARGAR PERFIL
  // ============================================================

  Future<void> _cargarPerfil() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _nombre = prefs.getString('user_nombre') ?? '';
      _apellidoPaterno =
          prefs.getString('user_apellido_paterno') ?? '';
      _apellidoMaterno =
          prefs.getString('user_apellido_materno') ?? '';
      _correo = prefs.getString('user_email') ?? '';
    });
  }

  // ============================================================
  // GUARDAR PERFIL
  // ============================================================

  Future<void> _guardarPerfil({
    required String nombre,
    required String apellidoPaterno,
    required String apellidoMaterno,
    required String correo,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('user_nombre', nombre);
    await prefs.setString(
      'user_apellido_paterno',
      apellidoPaterno,
    );
    await prefs.setString(
      'user_apellido_materno',
      apellidoMaterno,
    );
    await prefs.setString('user_email', correo);

    final userId = prefs.getInt('user_id') ?? 0;

    if (userId > 0) {
      await SQLHelper.updateUser(
        userId,
        nombre,
        correo,
        null,
        apellidoPaterno,
        apellidoMaterno,
      );
    }

    if (!mounted) return;

    setState(() {
      _nombre = nombre;
      _apellidoPaterno = apellidoPaterno;
      _apellidoMaterno = apellidoMaterno;
      _correo = correo;
    });
  }

  // ============================================================
  // OBTENER STOCK REAL DEL PRODUCTO
  // ============================================================

  int _obtenerStockDisponible(Map<String, dynamic> item) {
    final stockGuardado = item['stockDisponible'];

    if (stockGuardado is num) {
      return stockGuardado.toInt();
    }

    final productoOriginal = _productosDisponibles.firstWhere(
      (producto) => producto['id'] == item['id'],
      orElse: () => <String, dynamic>{},
    );

    return (productoOriginal['cantidad'] as num?)?.toInt() ?? 0;
  }

  // ============================================================
  // AGREGAR PRODUCTO AL CARRITO
  // ============================================================

  void _addToCart(Map<String, dynamic> producto) {
    final int idProducto =
        (producto['id'] as num).toInt();

    final int stockDisponible =
        (producto['cantidad'] as num?)?.toInt() ?? 0;

    if (stockDisponible <= 0) {
      _mostrarMensaje('Producto agotado.', Colors.orange);
      return;
    }

    final int indexEnCarrito =
        _cart.indexWhere((item) => item['id'] == idProducto);

    final int cantidadActualEnCarrito = indexEnCarrito != -1
        ? ((_cart[indexEnCarrito]['cantidad'] as num?)?.toInt() ?? 0)
        : 0;

    if (cantidadActualEnCarrito >= stockDisponible) {
      _mostrarMensaje(
        'No puedes agregar más. Stock disponible: $stockDisponible.',
        Colors.orange,
      );
      return;
    }

    setState(() {
      if (indexEnCarrito != -1) {
        _cart[indexEnCarrito]['cantidad'] =
            cantidadActualEnCarrito + 1;
      } else {
        final Map<String, dynamic> nuevoItem =
            Map<String, dynamic>.from(producto);

        nuevoItem['cantidad'] = 1;
        nuevoItem['stockDisponible'] = stockDisponible;
        _cart.add(nuevoItem);
      }

      _recalcularTotal();
    });

    widget.updateCart(_cart);
    _guardarCarritoEnPrefs();

    _mostrarMensaje(
      '${producto['nombre_product'] ?? 'Producto'} agregado al carrito.',
      null,
    );
  }

  void _cambiarCantidad(int index, int cambio) {
    if (index < 0 || index >= _cart.length) return;

    final item = _cart[index];
    final int stock = _obtenerStockDisponible(item);
    final int actual = (item['cantidad'] as num?)?.toInt() ?? 1;
    final int nuevaCantidad = actual + cambio;

    if (nuevaCantidad < 1) return;

    if (nuevaCantidad > stock) {
      _mostrarMensaje(
        'No puedes superar el stock disponible ($stock).',
        Colors.orange,
      );
      return;
    }

    setState(() {
      _cart[index]['cantidad'] = nuevaCantidad;
      _recalcularTotal();
    });

    widget.updateCart(_cart);
    _guardarCarritoEnPrefs();
  }

  void _mostrarMensaje(String mensaje, Color? color) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ============================================================
  // ELIMINAR DEL CARRITO
  // ============================================================

  Future<void> _removeFromCart(int index) async {
    if (index < 0 || index >= _cart.length) return;

    setState(() {
      _cart.removeAt(index);
      _recalcularTotal();
    });

    widget.updateCart(_cart);
    await _guardarCarritoEnPrefs();
  }

  String _precioTexto(num valor) {
    final double precio = valor.toDouble();
    return precio.toStringAsFixed(2);
  }

  double _obtenerPrecio(Map<String, dynamic> item) {
    final dynamic precio = item['precio'] ?? item['unitPrice'];

    if (precio is num) {
      return precio.toDouble();
    }

    return double.tryParse(precio?.toString() ?? '') ?? 0.0;
  }

  // ============================================================
  // CALCULAR TOTAL
  // ============================================================

  void _recalcularTotal() {
    _total = 0.0;

    for (var item in _cart) {
      final double price = _obtenerPrecio(item);

      int quantity =
          item['cantidad'] ?? item['quantity'] ?? 1;

      _total += price * quantity;
    }
  }

  // ============================================================
  // GUARDAR CARRITO
  // ============================================================

  Future<void> _guardarCarritoEnPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'user_cart',
      jsonEncode(_cart),
    );
  }

  // ============================================================
  // INTEGRACIÓN Y PAGO CON PAYPAL
  // ============================================================

  void _pagarConPaypal() {
    if (_cart.isEmpty) {
      _mostrarMensaje('El carrito está vacío.', Colors.orange);
      return;
    }

    final prefsEmail = _correo.trim();

    final List<Item> itemsPaypal = _cart.map((item) {
      final String nombre =
          (item['nombre_product'] ??
                  item['title'] ??
                  'Producto')
              .toString();

      final double precio = _obtenerPrecio(item);

      final int cantidad =
          (item['cantidad'] as num?)?.toInt() ?? 1;

      return Item(
        name: nombre,
        quantity: cantidad,
        price: precio.toStringAsFixed(2),
        currency: "USD",
      );
    }).toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (BuildContext context) => PaypalCheckoutView(
          sandboxMode: true,
          clientId: _paypalClientId,
          secretKey: _paypalSecretKey,
          returnURL: "https://samplesite.com/return",
          cancelURL: "https://samplesite.com/cancel",
          note: "Gracias por tu compra.",
          transactions: TransactionOption(
            payPalAmount: PayPalAmount(
              total: _total.toStringAsFixed(2),
              currency: "USD",
              details: PaymentDetails(
                subtotal: _total.toStringAsFixed(2),
                shipping: '0.00',
                shippingDiscount: 0,
              ),
            ),
            description: "Compra en Mi Tiendita Online",
            itemList: ItemList(
              items: itemsPaypal,
            ),
          ),
          onSuccess: (PaymentSuccessModel params) async {
            debugPrint("PAYPAL: ONSUCCESS -> $params");

            if (mounted && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }

            await _procesarCompraExitosa(
              emailDestino: prefsEmail,
              metodoPago: 'PayPal Sandbox',
            );
          },
          onError: (error) {
            debugPrint("PAYPAL: ONERROR -> $error");

            if (mounted && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }

            _mostrarMensaje(
              'Error al procesar el pago en PayPal.',
              Colors.red,
            );
          },
          onCancel: () {
            debugPrint("PAYPAL: ONCANCEL");

            if (mounted && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }

            _mostrarMensaje(
              'Pago cancelado. Tu carrito se conserva.',
              Colors.orange,
            );
          },
        ),
      ),
    );
  }

  // ============================================================
  // PROCESAR COMPRA EXITOSA
  // ============================================================

  Future<void> _procesarCompraExitosa({
    required String emailDestino,
    String metodoPago = 'Compra directa',
  }) async {
    if (_procesandoCompra || _cart.isEmpty) return;

    _procesandoCompra = true;

    final messenger = ScaffoldMessenger.of(context);

    final String codigoCompra =
        'COMP-${DateTime.now().millisecondsSinceEpoch}';

    try {
      final prefs = await SharedPreferences.getInstance();

      final int? userId = prefs.getInt('user_id');

      final String fecha = DateTime.now().toIso8601String();

      await SQLHelper.registrarTransaccion(
        codigoCompra: codigoCompra,
        userId: (userId != null && userId > 0) ? userId : null,
        total: _total,
        moneda: 'USD',
        metodoPago: metodoPago,
        estado: 'COMPLETADO',
        fecha: fecha,
      );

      for (final item in _cart) {
        final int id = (item['id'] as num).toInt();

        final int cantidadComprada =
            (item['cantidad'] as num?)?.toInt() ?? 0;

        final productoOriginal =
            _productosDisponibles.firstWhere(
          (p) => (p['id'] as num).toInt() == id,
          orElse: () => <String, dynamic>{},
        );

        if (productoOriginal.isEmpty) {
          throw Exception(
            'No se encontró el producto con ID $id.',
          );
        }

        final int stockActual =
            (productoOriginal['cantidad'] as num?)?.toInt() ?? 0;

        if (cantidadComprada <= 0 ||
            cantidadComprada > stockActual) {
          throw Exception(
            'El stock cambió para el producto ID $id.',
          );
        }

        await SQLHelper.updateProductStock(
          id,
          stockActual - cantidadComprada,
        );

        if (userId != null && userId > 0) {
          await SQLHelper.agregarAlHistorial(
            userId,
            id,
            (item['nombre_product'] ?? 'Producto').toString(),
            _obtenerPrecio(item),
            fecha,
          );
        }
      }

      if (emailDestino.isNotEmpty) {
        final bool enviado =
            await MailHelper.sendOrderSummaryEmail(
          toEmail: emailDestino,
          cartItems: List<Map<String, dynamic>>.from(_cart),
          total: _total,
        );

        if (!enviado) {
          debugPrint(
            'No se pudo enviar el correo de la compra $codigoCompra.',
          );
        }
      }

      if (mounted) {
        setState(() {
          _cart.clear();
          _total = 0.0;
        });
      }

      await prefs.remove('user_cart');

      widget.updateCart(_cart);

      await _cargarProductos();

      if (!mounted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '¡Compra registrada! Código: $codigoCompra',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 6),
        ),
      );

      debugPrint('COMPRA GUARDADA EN SQLITE: $codigoCompra');
    } catch (e) {
      debugPrint('Error al procesar compra: $e');

      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo guardar la compra: $e. '
              'Conserva tu comprobante y contacta al administrador.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      _procesandoCompra = false;
    }
  }

  // ============================================================
  // FINALIZAR COMPRA DIRECTA / TRADICIONAL
  // ============================================================

  Future<void> _finalizarCompra() async {
    if (_cart.isEmpty) {
      _mostrarMensaje('El carrito está vacío.', Colors.orange);
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    final String emailDestino =
        (prefs.getString('user_email') ?? _correo).trim();

    if (emailDestino.isEmpty) {
      _mostrarMensaje(
        'Primero agrega un correo electrónico en tu perfil.',
        Colors.orange,
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);

    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Procesando compra y enviando resumen al correo...',
        ),
      ),
    );

    try {
      for (final item in _cart) {
        final int id = (item['id'] as num).toInt();

        final int cantidadComprada =
            (item['cantidad'] as num?)?.toInt() ?? 0;

        final productoOriginal =
            _productosDisponibles.firstWhere(
          (p) => (p['id'] as num).toInt() == id,
          orElse: () => <String, dynamic>{},
        );

        if (productoOriginal.isEmpty) {
          throw Exception(
            'El producto con ID $id ya no está disponible.',
          );
        }

        final int stockActual =
            (productoOriginal['cantidad'] as num?)?.toInt() ?? 0;

        if (cantidadComprada <= 0) {
          throw Exception(
            'Cantidad inválida para el producto $id.',
          );
        }

        if (cantidadComprada > stockActual) {
          throw Exception(
            'No hay suficiente stock de '
            '"${productoOriginal['nombre_product']}". '
            'Disponible: $stockActual.',
          );
        }
      }

      await _procesarCompraExitosa(
        emailDestino: emailDestino,
        metodoPago: 'Compra directa / efectivo',
      );
    } catch (e) {
      debugPrint('Error al procesar compra: $e');

      if (!mounted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo completar la compra: $e'),
          backgroundColor: Colors.red,
        ),
      );

      await _cargarCarritoGuardado();
    }
  }

  // ============================================================
  // PANTALLA DE PERFIL
  // ============================================================

  void _abrirPerfil() {
    Navigator.pop(context);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PerfilPage(
          nombre: _nombre,
          apellidoPaterno: _apellidoPaterno,
          apellidoMaterno: _apellidoMaterno,
          correo: _correo,
          onGuardar: _guardarPerfil,
        ),
      ),
    );
  }

  // ============================================================
  // MOSTRAR CARRITO
  // ============================================================

  void _abrirCarrito() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.shopping_cart,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Carrito de compras',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: _cart.isEmpty
                        ? const Center(
                            child: Text(
                              'El carrito está vacío',
                              style: TextStyle(fontSize: 17),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _cart.length,
                            itemBuilder: (context, index) {
                              final item = _cart[index];

                              String title =
                                  item['nombre_product'] ??
                                      item['title'] ??
                                      item['nombre'] ??
                                      'Producto';

                              int quantity =
                                  item['cantidad'] ??
                                      item['quantity'] ??
                                      1;

                              double price = _obtenerPrecio(item);

                              final int stock =
                                  _obtenerStockDisponible(item);

                              return Card(
                                margin:
                                    const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.shopping_bag,
                                        size: 32,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: const TextStyle(
                                                fontWeight:
                                                    FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '\$${_precioTexto(price)} c/u',
                                            ),
                                            Text(
                                              'Stock: $stock',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: stock > 0
                                                    ? Colors.grey
                                                    : Colors.red,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Disminuir',
                                            onPressed: quantity > 1
                                                ? () {
                                                    _cambiarCantidad(
                                                      index,
                                                      -1,
                                                    );
                                                    setModalState(() {});
                                                  }
                                                : null,
                                            icon: const Icon(
                                              Icons.remove_circle_outline,
                                            ),
                                          ),
                                          SizedBox(
                                            width: 30,
                                            child: Text(
                                              '$quantity',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight:
                                                    FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Aumentar',
                                            onPressed: quantity < stock
                                                ? () {
                                                    _cambiarCantidad(
                                                      index,
                                                      1,
                                                    );
                                                    setModalState(() {});
                                                  }
                                                : null,
                                            icon: const Icon(
                                              Icons.add_circle_outline,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Eliminar',
                                            icon: const Icon(
                                              Icons.delete,
                                              color: Colors.red,
                                            ),
                                            onPressed: () async {
                                              await _removeFromCart(index);
                                              setModalState(() {});
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total:',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '\$${_precioTexto(_total)}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.payment),
                            label: const Text('Pagar con PayPal'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  const Color(0xFF0070BA),
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                            onPressed: _cart.isEmpty
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    _pagarConPaypal();
                                  },
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              Icons.check_circle_outline,
                            ),
                            label: const Text(
                              'Compra Directa / Efectivo',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                            onPressed: _cart.isEmpty
                                ? null
                                : () async {
                                    Navigator.pop(context);
                                    await _finalizarCompra();
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // CAMBIAR TEMA
  // ============================================================

  void _cambiarTema() {
    Navigator.pop(context);

    if (widget.onToggleTheme != null) {
      widget.onToggleTheme!();
    }
  }

  // ============================================================
  // CERRAR SESIÓN
  // ============================================================

  Future<void> _cerrarSesion() async {
    Navigator.pop(context);

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cerrar sesión'),
          content: const Text(
            '¿Seguro que deseas cerrar sesión?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar sesión'),
            ),
          ],
        );
      },
    );

    if (confirmar != true) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('user_email');
    await prefs.remove('user_cart');

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginPage(),
      ),
      (route) => false,
    );
  }

  int _cantidadTotalCarrito() {
    return _cart.fold<int>(
      0,
      (total, item) =>
          total + ((item['cantidad'] as num?)?.toInt() ?? 0),
    );
  }

  // ============================================================
  // MENÚ LATERAL CON GESTOPAGO INTEGRADO
  // ============================================================

  Widget _crearMenu() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.shopping_bag,
                  size: 48,
                  color: Colors.white,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mi Tiendita Online',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _correo.isNotEmpty ? _correo : 'Usuario',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Catálogo
          ListTile(
            leading: const Icon(Icons.inventory_2),
            title: const Text('Catálogo de productos'),
            onTap: () {
              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Ya estás en el catálogo de productos.',
                  ),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),

          // Perfil
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Mi perfil'),
            subtitle: const Text('Ver y modificar mis datos'),
            onTap: _abrirPerfil,
          ),

          // Carrito
          ListTile(
            leading: Badge(
              isLabelVisible: _cart.isNotEmpty,
              label: Text('${_cantidadTotalCarrito()}'),
              child: const Icon(Icons.shopping_cart),
            ),
            title: const Text('Carrito de compras'),
            onTap: () {
              Navigator.pop(context);
              _abrirCarrito();
            },
          ),

          // Ubicaciones
          ListTile(
            leading: const Icon(Icons.location_on),
            title: const Text('Ubicaciones'),
            onTap: () {
              Navigator.pop(context);

              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const UbicacionPage(),
                ),
              );
            },
          ),

          // ======================================================
          // NUEVA INTEGRACIÓN: GESTOPAGO
          // Abre tu pantalla real de recargas y consulta de catálogo.
          // ======================================================

          ListTile(
            leading: const Icon(Icons.phone_android),
            title: const Text('Recargas telefónicas'),
            subtitle: const Text(
              'Consultar servicios disponibles',
            ),
            onTap: () {
              Navigator.pop(context);

              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const GestoPagoPage(),
                ),
              );
            },
          ),

          // Cambiar tema
          ListTile(
            leading: const Icon(Icons.brightness_6),
            title: const Text('Cambiar Tema'),
            onTap: _cambiarTema,
          ),

          const Divider(),

          // Cerrar sesión
          ListTile(
            leading: const Icon(
              Icons.logout,
              color: Colors.red,
            ),
            title: const Text(
              'Cerrar sesión',
              style: TextStyle(color: Colors.red),
            ),
            onTap: _cerrarSesion,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD PRINCIPAL
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catálogo de Productos'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: _cart.isNotEmpty,
              label: Text('${_cantidadTotalCarrito()}'),
              child: const Icon(Icons.shopping_cart),
            ),
            onPressed: _abrirCarrito,
          ),
        ],
      ),
      drawer: _crearMenu(),
      body: _isLoadingProducts
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _productosDisponibles.isEmpty
              ? const Center(
                  child: Text('No hay productos disponibles.'),
                )
              : ListView.builder(
                  itemCount: _productosDisponibles.length,
                  itemBuilder: (context, index) {
                    final producto =
                        _productosDisponibles[index];

                    final int stock =
                        (producto['cantidad'] as num?)?.toInt() ?? 0;

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: ListTile(
                        leading: producto['imagen'] != null &&
                                producto['imagen']
                                    .toString()
                                    .isNotEmpty
                            ? Image.network(
                                producto['imagen'],
                                width: 50,
                                height: 50,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) =>
                                    const Icon(
                                  Icons.shopping_bag,
                                  size: 40,
                                ),
                              )
                            : const Icon(
                                Icons.shopping_bag,
                                size: 40,
                              ),
                        title: Text(
                          producto['nombre_product'] ?? 'Sin Nombre',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Precio: \$${_precioTexto(_obtenerPrecio(producto))}\n'
                          'Stock: $stock',
                        ),
                        trailing: ElevatedButton(
                          onPressed: stock > 0
                              ? () => _addToCart(producto)
                              : null,
                          child: Text(
                            stock > 0 ? 'Agregar' : 'Agotado',
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

// ============================================================
// PANTALLA DE PERFIL
// ============================================================

class PerfilPage extends StatefulWidget {
  final String nombre;
  final String apellidoPaterno;
  final String apellidoMaterno;
  final String correo;

  final Function({
    required String nombre,
    required String apellidoPaterno,
    required String apellidoMaterno,
    required String correo,
  }) onGuardar;

  const PerfilPage({
    super.key,
    required this.nombre,
    required this.apellidoPaterno,
    required this.apellidoMaterno,
    required this.correo,
    required this.onGuardar,
  });

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  late TextEditingController _nombreCtrl;
  late TextEditingController _paternoCtrl;
  late TextEditingController _maternoCtrl;
  late TextEditingController _correoCtrl;

  @override
  void initState() {
    super.initState();

    _nombreCtrl = TextEditingController(text: widget.nombre);
    _paternoCtrl =
        TextEditingController(text: widget.apellidoPaterno);
    _maternoCtrl =
        TextEditingController(text: widget.apellidoMaterno);
    _correoCtrl = TextEditingController(text: widget.correo);
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _paternoCtrl.dispose();
    _maternoCtrl.dispose();
    _correoCtrl.dispose();

    super.dispose();
  }

  void _guardar() {
    widget.onGuardar(
      nombre: _nombreCtrl.text.trim(),
      apellidoPaterno: _paternoCtrl.text.trim(),
      apellidoMaterno: _maternoCtrl.text.trim(),
      correo: _correoCtrl.text.trim(),
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Perfil actualizado correctamente.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Perfil'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _paternoCtrl,
              decoration: const InputDecoration(
                labelText: 'Apellido Paterno',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _maternoCtrl,
              decoration: const InputDecoration(
                labelText: 'Apellido Materno',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _correoCtrl,
              decoration: const InputDecoration(
                labelText: 'Correo Electrónico',
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _guardar,
                child: const Text('Guardar Cambios'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
