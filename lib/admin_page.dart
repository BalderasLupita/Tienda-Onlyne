import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'sqlhelper.dart';
import 'login_page.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Administrador'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (context) => const LoginPage(),
                ),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.admin_panel_settings,
              size: 80,
            ),
            const SizedBox(height: 20),
            const Text(
              'Bienvenido Administrador',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              icon: const Icon(Icons.people),
              label: const Text('Ver usuarios'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ListaUsuariosPage(),
                  ),
                );
              },
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              icon: const Icon(Icons.shopping_bag),
              label: const Text('Gestionar Productos'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const GestionProductosPage(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// LISTA DE USUARIOS (EDITAR Y ELIMINAR)
// ==========================================

class ListaUsuariosPage extends StatefulWidget {
  const ListaUsuariosPage({super.key});

  @override
  State<ListaUsuariosPage> createState() => _ListaUsuariosPageState();
}

class _ListaUsuariosPageState extends State<ListaUsuariosPage> {
  List<Map<String, dynamic>> _users = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _refreshUsers();
  }

  Future<void> _refreshUsers() async {
    setState(() {
      _cargando = true;
    });

    try {
      final data = await SQLHelper.getUsers();

      if (!mounted) return;

      setState(() {
        _users = data;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _cargando = false;
      });
    }
  }

  void _mostrarDialogoEditar(Map<String, dynamic> user) {
    final nombreController = TextEditingController(text: user['nombre']);
    final correoController = TextEditingController(text: user['correo']);
    int selectedRoleId = user['role_id'];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Editar a ${user['nombre']}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nombreController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: correoController,
                      decoration: const InputDecoration(
                        labelText: 'Correo',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: selectedRoleId,
                      decoration: const InputDecoration(
                        labelText: 'Rol de usuario',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 1,
                          child: Text('Administrador'),
                        ),
                        DropdownMenuItem(
                          value: 2,
                          child: Text('Usuario'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedRoleId = val;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    await SQLHelper.updateUser(
                      user['id'],
                      nombreController.text.trim(),
                      correoController.text.trim(),
                      selectedRoleId,
                    );

                    if (!mounted) return;
                    Navigator.pop(ctx);
                    _refreshUsers();

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Usuario actualizado correctamente'),
                      ),
                    );
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteUser(int id, String nombre) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar usuario'),
        content: Text('¿Estás seguro de eliminar a $nombre?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await SQLHelper.deleteUser(id);
      _refreshUsers();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Usuario $nombre eliminado')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista de Usuarios'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshUsers,
          ),
        ],
      ),
      body: _cargando
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _users.isEmpty
              ? const Center(
                  child: Text('No hay usuarios registrados.'),
                )
              : ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    final bool esAdmin = user['role_id'] == 1;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: esAdmin
                            ? Colors.red.shade100
                            : Colors.blue.shade100,
                        child: Icon(
                          esAdmin ? Icons.security : Icons.person,
                          color: esAdmin ? Colors.red : Colors.blue,
                        ),
                      ),
                      title: Text(
                        user['nombre'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${user['correo']} | Rol: ${user['rol']}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _mostrarDialogoEditar(user),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteUser(
                              user['id'],
                              user['nombre'].toString(),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

// ==========================================
// GESTIÓN DE PRODUCTOS (CREAR, EDITAR, ELIMINAR Y SINCRONIZAR)
// ==========================================

class GestionProductosPage extends StatefulWidget {
  const GestionProductosPage({super.key});

  @override
  State<GestionProductosPage> createState() => _GestionProductosPageState();
}

class _GestionProductosPageState extends State<GestionProductosPage> {
  List<Map<String, dynamic>> _products = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _refreshProducts();
  }

  Future<void> _refreshProducts() async {
    if (!mounted) return;
    setState(() => _cargando = true);

    // 1. Descargar productos de la API e insertarlos en SQLite si no existen
    try {
      final response = await http.get(Uri.parse('https://fakestoreapi.com/products'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        for (var item in data) {
          await SQLHelper.createProduct(
            item['title'] ?? 'Sin nombre',
            (item['price'] is num) ? (item['price'] as num).toDouble() : 0.0,
            100, // Stock por defecto
            item['image'] ?? '',
            id: item['id'], // Conserva los IDs originales de la API (1 a 20)
          );
        }
      }
    } catch (e) {
      debugPrint('Error al sincronizar con la API FakeStore: $e');
    }

    // 2. Cargar todos los productos acumulados en la base de datos SQLite
    final data = await SQLHelper.getProducts();
    if (mounted) {
      setState(() {
        _products = data;
        _cargando = false;
      });
    }
  }

  void _mostrarFormularioProducto([Map<String, dynamic>? product]) {
    final nombreController = TextEditingController(
        text: product != null ? product['nombre_product'] : '');
    final precioController = TextEditingController(
        text: product != null ? product['precio'].toString() : '');
    final cantidadController = TextEditingController(
        text: product != null ? product['cantidad'].toString() : '');
    final imagenController =
        TextEditingController(text: product != null ? product['imagen'] : '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      elevation: 5,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          top: 15,
          left: 15,
          right: 15,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              product == null ? 'Agregar Nuevo Producto' : 'Editar Producto',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nombreController,
              decoration: const InputDecoration(labelText: 'Nombre del Producto'),
            ),
            TextField(
              controller: precioController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Precio'),
            ),
            TextField(
              controller: cantidadController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Stock/Cantidad'),
            ),
            TextField(
              controller: imagenController,
              decoration: const InputDecoration(labelText: 'URL de Imagen (Opcional)'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                final nombre = nombreController.text.trim();
                final precio = double.tryParse(precioController.text) ?? 0.0;
                final cantidad = int.tryParse(cantidadController.text) ?? 0;
                final imagen = imagenController.text.trim();

                if (nombre.isEmpty) return;

                if (product == null) {
                  // Generamos un ID único alto para que no colisione con la API FakeStore (IDs 1-20)
                  final int uniqueId = DateTime.now().millisecondsSinceEpoch % 1000000000;
                  await SQLHelper.createProduct(
                    nombre,
                    precio,
                    cantidad,
                    imagen,
                    id: uniqueId,
                  );
                } else {
                  await SQLHelper.updateProduct(
                      product['id'], nombre, precio, cantidad, imagen);
                }

                if (mounted) {
                  Navigator.pop(ctx);
                  _refreshProducts();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Producto guardado correctamente'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: Text(product == null ? 'Crear' : 'Actualizar'),
            ),
          ],
        ),
      ),
    );
  }

  void _eliminarProducto(int id) async {
    await SQLHelper.deleteProduct(id);
    _refreshProducts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Producto eliminado correctamente')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión de Productos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshProducts,
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? const Center(child: Text('No hay productos guardados.'))
              : ListView.builder(
                  itemCount: _products.length,
                  itemBuilder: (context, index) {
                    final item = _products[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: ListTile(
                        leading: item['imagen'] != null &&
                                item['imagen'].toString().isNotEmpty
                            ? Image.network(
                                item['imagen'],
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) =>
                                    const Icon(Icons.shopping_bag),
                              )
                            : const Icon(Icons.shopping_bag),
                        title: Text(item['nombre_product'] ?? ''),
                        subtitle: Text(
                            'Precio: \$${item['precio']} | Stock: ${item['cantidad']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.orange),
                              onPressed: () => _mostrarFormularioProducto(item),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _eliminarProducto(item['id']),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _mostrarFormularioProducto(),
        child: const Icon(Icons.add),
      ),
    );
  }
}