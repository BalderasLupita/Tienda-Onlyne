import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class SQLHelper {
  static Database? _db;

  // ==========================================
  // BASE DE DATOS
  // ==========================================

  static Future<Database> db() async {
    if (_db != null && _db!.isOpen) return _db!;

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'app_database.db');

    _db = await openDatabase(
      path,
      version: 5,
      onCreate: (database, version) async {
        await createTables(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await _addColumnIfMissing(
            database,
            'user_app',
            'apellido_paterno',
            "TEXT NOT NULL DEFAULT ''",
          );

          await _addColumnIfMissing(
            database,
            'user_app',
            'apellido_materno',
            "TEXT NOT NULL DEFAULT ''",
          );
        }

        if (oldVersion < 4) {
          await _createTransactionsTable(database);
        }
      },
    );

    return _db!;
  }

  static Future<void> createTables(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS roles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS user_app (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        apellido_paterno TEXT NOT NULL DEFAULT '',
        apellido_materno TEXT NOT NULL DEFAULT '',
        correo TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role_id INTEGER NOT NULL,
        FOREIGN KEY (role_id) REFERENCES roles (id)
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS productos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre_product TEXT NOT NULL,
        precio REAL NOT NULL,
        cantidad INTEGER NOT NULL,
        imagen TEXT
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS historial_compras (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        producto_id INTEGER NOT NULL,
        nombre_product TEXT NOT NULL,
        precio REAL NOT NULL,
        fecha TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES user_app (id),
        FOREIGN KEY (producto_id) REFERENCES productos (id)
      )
    ''');

    await _createTransactionsTable(database);

    await database.insert(
      'roles',
      {'id': 1, 'nombre': 'Administrador'},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await database.insert(
      'roles',
      {'id': 2, 'nombre': 'Usuario'},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }


  static Future<void> _createTransactionsTable(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS transacciones (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        codigo_compra TEXT NOT NULL UNIQUE,
        user_id INTEGER,
        total REAL NOT NULL,
        moneda TEXT NOT NULL DEFAULT 'USD',
        metodo_pago TEXT NOT NULL,
        referencia_paypal TEXT,
        estado TEXT NOT NULL,
        fecha TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES user_app (id)
      )
    ''');
  }

  static Future<void> _addColumnIfMissing(
    Database database,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await database.rawQuery(
      'PRAGMA table_info($table)',
    );

    final exists = columns.any(
      (columnInfo) => columnInfo['name'] == column,
    );

    if (!exists) {
      await database.execute(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }

  // ==========================================
  // USUARIOS
  // ==========================================

  // Registro normal con rol especificado.
  static Future<int> createUser(
    String nombre,
    String correo,
    String password,
    int roleId, {
    String apellidoPaterno = '',
    String apellidoMaterno = '',
  }) async {
    final database = await db();

    return await database.insert(
      'user_app',
      {
        'nombre': nombre.trim(),
        'apellido_paterno': apellidoPaterno.trim(),
        'apellido_materno': apellidoMaterno.trim(),
        'correo': correo.trim().toLowerCase(),
        'password': password,
        'role_id': roleId,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // Registro automático:
  // Primer usuario = Administrador.
  // Segundo usuario = Administrador.
  // Tercer usuario en adelante = Usuario.
  static Future<int> createUserWithAutomaticRole(
    String nombre,
    String correo,
    String password, {
    String apellidoPaterno = '',
    String apellidoMaterno = '',
  }) async {
    final database = await db();

    return await database.transaction((txn) async {
      final result = await txn.rawQuery(
        'SELECT COUNT(*) AS total FROM user_app',
      );

      final total = (result.first['total'] as int?) ?? 0;

      final int roleId = total < 2 ? 1 : 2;

      return await txn.insert(
        'user_app',
        {
          'nombre': nombre.trim(),
          'apellido_paterno': apellidoPaterno.trim(),
          'apellido_materno': apellidoMaterno.trim(),
          'correo': correo.trim().toLowerCase(),
          'password': password,
          'role_id': roleId,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  static Future<List<Map<String, dynamic>>> getUsers() async {
    final database = await db();

    return await database.rawQuery('''
      SELECT u.*, r.nombre AS rol
      FROM user_app u
      LEFT JOIN roles r ON u.role_id = r.id
      ORDER BY u.id DESC
    ''');
  }

  static Future<Map<String, dynamic>?> login(
    String correo,
    String password,
  ) async {
    final database = await db();

    final result = await database.query(
      'user_app',
      where: 'correo = ? AND password = ?',
      whereArgs: [
        correo.trim().toLowerCase(),
        password,
      ],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  static Future<Map<String, dynamic>?> getUserById(
    int id,
  ) async {
    final database = await db();

    final result = await database.query(
      'user_app',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  static Future<Map<String, dynamic>?> getUserByEmail(
    String correo,
  ) async {
    final database = await db();

    final result = await database.query(
      'user_app',
      where: 'correo = ?',
      whereArgs: [correo.trim().toLowerCase()],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  static Future<int> updateUser(
    int id,
    String nombre,
    String correo, [
    int? roleId,
    String apellidoPaterno = '',
    String apellidoMaterno = '',
  ]) async {
    final database = await db();

    final data = <String, dynamic>{
      'nombre': nombre.trim(),
      'apellido_paterno': apellidoPaterno.trim(),
      'apellido_materno': apellidoMaterno.trim(),
      'correo': correo.trim().toLowerCase(),
    };

    if (roleId != null) {
      data['role_id'] = roleId;
    }

    return await database.update(
      'user_app',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<int> updateUserPassword(
    String correo,
    String newPassword,
  ) async {
    final database = await db();

    return await database.update(
      'user_app',
      {'password': newPassword},
      where: 'correo = ?',
      whereArgs: [correo.trim().toLowerCase()],
    );
  }

  static Future<int> deleteUser(int id) async {
    final database = await db();

    return await database.delete(
      'user_app',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // TRANSACCIONES / CÓDIGOS DE COMPRA
  // ==========================================

  static Future<int> registrarTransaccion({
    required String codigoCompra,
    int? userId,
    required double total,
    String moneda = 'USD',
    required String metodoPago,
    String? referenciaPaypal,
    String estado = 'COMPLETADO',
    required String fecha,
  }) async {
    final database = await db();

    return database.insert(
      'transacciones',
      {
        'codigo_compra': codigoCompra,
        'user_id': userId,
        'total': total,
        'moneda': moneda,
        'metodo_pago': metodoPago,
        'referencia_paypal': referenciaPaypal,
        'estado': estado,
        'fecha': fecha,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  static Future<List<Map<String, dynamic>>> getTransaccionesUsuario(
    int userId,
  ) async {
    final database = await db();
    return database.query(
      'transacciones',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id DESC',
    );
  }

  // ==========================================
  // PRODUCTOS
  // ==========================================

  static Future<int> createProduct(
    String nombreProduct,
    double precio,
    int cantidad,
    String? imagen, {
    int? id,
  }) async {
    final database = await db();

    final data = <String, dynamic>{
      'nombre_product': nombreProduct.trim(),
      'precio': precio,
      'cantidad': cantidad < 0 ? 0 : cantidad,
      'imagen': imagen,
    };

    if (id != null) {
      data['id'] = id;
    }

    return await database.insert(
      'productos',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Map<String, dynamic>>> getProducts() async {
    final database = await db();

    return await database.query(
      'productos',
      orderBy: 'id DESC',
    );
  }

  static Future<int> updateProduct(
    int id,
    String nombreProduct,
    double precio,
    int cantidad,
    String? imagen,
  ) async {
    final database = await db();

    return await database.update(
      'productos',
      {
        'nombre_product': nombreProduct.trim(),
        'precio': precio,
        'cantidad': cantidad < 0 ? 0 : cantidad,
        'imagen': imagen,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<int> updateProductStock(
    int id,
    int newStock,
  ) async {
    final database = await db();

    if (newStock < 0) newStock = 0;

    return await database.update(
      'productos',
      {'cantidad': newStock},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<int> deleteProduct(int id) async {
    final database = await db();

    return await database.delete(
      'productos',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // HISTORIAL Y RECOMENDACIONES
  // ==========================================

  static Future<int> agregarAlHistorial(
    int userId,
    int productoId,
    String nombreProduct,
    double precio,
    String fecha,
  ) async {
    final database = await db();

    return await database.insert(
      'historial_compras',
      {
        'user_id': userId,
        'producto_id': productoId,
        'nombre_product': nombreProduct,
        'precio': precio,
        'fecha': fecha,
      },
    );
  }

  static Future<List<Map<String, dynamic>>> getHistorialUsuario(
    int userId,
  ) async {
    final database = await db();

    return await database.query(
      'historial_compras',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id DESC',
    );
  }

  static Future<List<Map<String, dynamic>>> getRecomendaciones(
    int userId,
  ) async {
    final database = await db();

    return await database.rawQuery('''
      SELECT p.*
      FROM productos p
      WHERE p.id IN (
        SELECT DISTINCT producto_id
        FROM historial_compras
        WHERE user_id = ?
      )
      AND p.cantidad > 0
      ORDER BY p.id DESC
    ''', [userId]);
  }
}
