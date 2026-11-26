import 'package:flutter/material.dart';

import 'productos_online_screen.dart';

class UsuarioPage extends StatefulWidget {
  final VoidCallback? onToggleTheme;

  const UsuarioPage({
    super.key,
    this.onToggleTheme,
  });

  @override
  State<UsuarioPage> createState() => _UsuarioPageState();
}

class _UsuarioPageState extends State<UsuarioPage> {
  List<Map<String, dynamic>> _cart = [];

  void _updateCart(List<Map<String, dynamic>> cart) {
    if (!mounted) return;
    setState(() {
      _cart = cart.map((e) => Map<String, dynamic>.from(e)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProductosOnlineScreen(
      onToggleTheme: widget.onToggleTheme,
      updateCart: _updateCart,
    );
  }
}