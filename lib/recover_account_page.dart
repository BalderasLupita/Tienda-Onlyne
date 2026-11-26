import 'dart:math';

import 'package:flutter/material.dart';

import 'mail_helper.dart';
import 'sqlhelper.dart';

class RecoverAccountPage extends StatefulWidget {
  const RecoverAccountPage({
    super.key,
  });

  @override
  State<RecoverAccountPage> createState() =>
      _RecoverAccountPageState();
}

class _RecoverAccountPageState
    extends State<RecoverAccountPage> {
  final TextEditingController _emailController =
      TextEditingController();

  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String _generarPasswordTemporal() {
    const caracteres =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

    final random = Random();

    return List.generate(
      10,
      (_) => caracteres[
          random.nextInt(caracteres.length)],
    ).join();
  }

  Future<void> _recoverPassword() async {
    final email =
        _emailController.text.trim().toLowerCase();

    if (email.isEmpty || !email.contains('@')) {
      _mostrarMensaje(
        'Escribe un correo electrónico válido.',
        error: true,
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      final usuarios = await SQLHelper.getUsers();

      Map<String, dynamic>? user;

      for (final item in usuarios) {
        if (item['correo']
                .toString()
                .toLowerCase() ==
            email) {
          user = item;
          break;
        }
      }

      if (user == null) {
        _mostrarMensaje(
          'No existe una cuenta con ese correo.',
          error: true,
        );
        return;
      }

      final tempPassword = _generarPasswordTemporal();

      // Actualizamos la contraseña por correo en la BD
      await SQLHelper.updateUserPassword(
        email,
        tempPassword,
      );

      final enviado = await MailHelper.sendEmail(
        recipientEmail: email,
        subject: 'Recuperación de contraseña - Mi Tiendita',
        bodyText:
            'Hola ${user['nombre']}.\n\n'
            'Tu nueva contraseña temporal es:\n'
            '$tempPassword\n\n'
            'Te recomendamos cambiarla después de iniciar sesión.\n\n'
            'Mi Tiendita Online',
      );

      if (!enviado) {
        _mostrarMensaje(
          'No se pudo enviar el correo. '
          'Revisa la configuración de Gmail.',
          error: true,
        );
        return;
      }

      if (!mounted) return;

      _mostrarMensaje(
        'Se envió una contraseña temporal a tu correo.',
      );

      Navigator.pop(context);
    } catch (e) {
      debugPrint('Error en recuperación: $e');

      if (mounted) {
        _mostrarMensaje(
          'No se pudo recuperar la cuenta: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _mostrarMensaje(
    String mensaje, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar contraseña'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.lock_reset,
                    size: 80,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Recuperar contraseña',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Escribe el correo de tu cuenta y '
                    'recibirás una contraseña temporal.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 25),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !_loading,
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.email),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _loading ? null : _recoverPassword,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.email,
                            ),
                      label: Text(
                        _loading
                            ? 'Enviando...'
                            : 'Recuperar contraseña',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}