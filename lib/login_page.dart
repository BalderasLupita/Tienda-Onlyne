import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sqlhelper.dart';
import 'mail_helper.dart';
import 'registro_page.dart';
import 'usuario_page.dart';
import 'admin_page.dart';
import 'otp_screen.dart';
import 'recover_account_page.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onToggleTheme;

  const LoginPage({
    super.key,
    this.onToggleTheme,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _correoController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  bool _cargando = false;
  bool _ocultarPassword = true;

  @override
  void dispose() {
    _correoController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _cargando = true;
    });

    try {
      final usuario = await SQLHelper.login(
        _correoController.text.trim(),
        _passwordController.text,
      );

      if (usuario == null) {
        _mostrarMensaje(
          'Correo o contraseña incorrectos.',
          error: true,
        );
        return;
      }

      await _guardarSesion(usuario);

      final correo = usuario['correo'].toString();
      final nombre = usuario['nombre'].toString();

      final codigo =
          (100000 +
                  DateTime.now().millisecondsSinceEpoch % 900000)
              .toString();

      final enviado = await MailHelper.sendEmail(
        recipientEmail: correo,
        subject: 'Código de verificación - Mi Tiendita',
        bodyText:
            'Hola $nombre.\n\n'
            'Tu código de verificación es: $codigo\n\n'
            'Si no solicitaste este código, ignora este mensaje.',
      );

      if (!enviado) {
        _mostrarMensaje(
          'No se pudo enviar el código de verificación. '
          'Revisa la configuración de Gmail.',
          error: true,
        );
        return;
      }

      if (!mounted) return;

      final resultado = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => OTPPage(
            email: correo,
            codigoCorrecto: codigo,
          ),
        ),
      );

      if (resultado != true || !mounted) return;

      final roleId =
          ((usuario['role_id'] ?? 2) as num).toInt();

      if (roleId == 1) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => const AdminPage(),
          ),
          (route) => false,
        );
      } else {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => UsuarioPage(
              onToggleTheme: widget.onToggleTheme,
            ),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('Error en login: $e');

      if (mounted) {
        _mostrarMensaje(
          'No se pudo iniciar sesión: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
        });
      }
    }
  }

  Future<void> _loginGoogle() async {
    setState(() {
      _cargando = true;
    });

    try {
      final googleSignIn = GoogleSignIn();
      final account = await googleSignIn.signIn();

      if (account == null) return;

      final correo =
          account.email.trim().toLowerCase();

      final nombre =
          account.displayName?.trim().isNotEmpty == true
              ? account.displayName!.trim()
              : 'Usuario Google';

      final usuarios = await SQLHelper.getUsers();

      Map<String, dynamic>? usuario;

      for (final item in usuarios) {
        if (item['correo']
                .toString()
                .toLowerCase() ==
            correo) {
          usuario = item;
          break;
        }
      }

      if (usuario == null) {
        final id = await SQLHelper.createUser(
          nombre,
          correo,
          'google_auth_oauth',
          2,
        );

        usuario = await SQLHelper.getUserById(id);
      }

      if (usuario == null) {
        throw Exception(
          'No se pudo crear o recuperar el usuario.',
        );
      }

      await _guardarSesion(usuario);

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => UsuarioPage(
            onToggleTheme: widget.onToggleTheme,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      debugPrint('Error con Google: $e');

      if (mounted) {
        _mostrarMensaje(
          'No se pudo iniciar sesión con Google: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
        });
      }
    }
  }

  Future<void> _guardarSesion(
    Map<String, dynamic> usuario,
  ) async {
    final prefs =
        await SharedPreferences.getInstance();

    await prefs.setInt(
      'user_id',
      ((usuario['id'] ?? 0) as num).toInt(),
    );

    await prefs.setString(
      'user_email',
      (usuario['correo'] ?? '').toString(),
    );

    await prefs.setString(
      'user_nombre',
      (usuario['nombre'] ?? '').toString(),
    );

    await prefs.setString(
      'user_apellido_paterno',
      (usuario['apellido_paterno'] ?? '').toString(),
    );

    await prefs.setString(
      'user_apellido_materno',
      (usuario['apellido_materno'] ?? '').toString(),
    );
  }

  void _mostrarMensaje(
    String mensaje, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: error ? Colors.red : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Iniciar sesión'),
        actions: [
          if (widget.onToggleTheme != null)
            IconButton(
              tooltip: 'Cambiar tema',
              onPressed: widget.onToggleTheme,
              icon: Icon(
                Theme.of(context).brightness ==
                        Brightness.dark
                    ? Icons.light_mode
                    : Icons.dark_mode,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    const Icon(
                      Icons.shopping_bag,
                      size: 80,
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Mi Tiendita Online',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 30),
                    TextFormField(
                      controller: _correoController,
                      keyboardType:
                          TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Correo electrónico',
                        prefixIcon:
                            Icon(Icons.email),
                        border:
                            OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final texto =
                            value?.trim() ?? '';

                        if (texto.isEmpty) {
                          return 'Escribe tu correo.';
                        }

                        if (!texto.contains('@')) {
                          return 'Correo no válido.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
                    TextFormField(
                      controller:
                          _passwordController,
                      obscureText:
                          _ocultarPassword,
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        prefixIcon:
                            const Icon(Icons.lock),
                        border:
                            const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _ocultarPassword =
                                  !_ocultarPassword;
                            });
                          },
                          icon: Icon(
                            _ocultarPassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if ((value ?? '').isEmpty) {
                          return 'Escribe tu contraseña.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed:
                            _cargando ? null : _login,
                        child: Padding(
                          padding:
                              const EdgeInsets.all(13),
                          child: _cargando
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Iniciar sesión',
                                  style:
                                      TextStyle(
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed:
                            _cargando
                                ? null
                                : _loginGoogle,
                        icon: const Icon(
                          Icons.login,
                        ),
                        label: const Text(
                          'Continuar con Google',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _cargando
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const RecoverAccountPage(),
                                ),
                              );
                            },
                      child: const Text(
                        '¿Olvidaste tu contraseña?',
                      ),
                    ),
                    TextButton(
                      onPressed: _cargando
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const RegistroPage(),
                                ),
                              );
                            },
                      child: const Text(
                        'Crear una cuenta',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
