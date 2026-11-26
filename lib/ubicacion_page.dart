import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class UbicacionPage extends StatefulWidget {
  const UbicacionPage({super.key});

  @override
  State<UbicacionPage> createState() => _UbicacionPageState();
}

class _UbicacionPageState extends State<UbicacionPage> {
  final MapController _mapController = MapController();
  LatLng _currentPosition = const LatLng(19.432608, -99.133209); // Ubicación inicial (CDMX)
  String _direccion = "Cargando dirección...";
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getUserLocation();
  }

  /// Obtiene la posición GPS actual del usuario
  Future<void> _getUserLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      setState(() {
        _direccion = "El servicio de GPS está desactivado.";
        _isLoading = false;
      });
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final newPosition = LatLng(position.latitude, position.longitude);

      if (!mounted) return;
      setState(() {
        _currentPosition = newPosition;
      });

      _mapController.move(newPosition, 16.0);

      // Convertir coordenadas a dirección de calle
      await _obtenerDireccion(newPosition);
    } else {
      if (!mounted) return;
      setState(() {
        _direccion = "Permiso de ubicación denegado.";
        _isLoading = false;
      });
    }
  }

  /// Convierte Latitud y Longitud en texto con dirección legible
  Future<void> _obtenerDireccion(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        if (!mounted) return;
        setState(() {
          _direccion =
              '${place.street}, ${place.subLocality}, ${place.locality}, ${place.country}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _direccion =
            'Lat: ${position.latitude.toStringAsFixed(4)}, Lng: ${position.longitude.toStringAsFixed(4)}';
        _isLoading = false;
      });
    }
  }

  /// Procesa y guarda la compra retornando la ubicación
  void _confirmarYGuardarUbicacion() {
    final datosUbicacion = {
      'latitude': _currentPosition.latitude,
      'longitude': _currentPosition.longitude,
      'direccion': _direccion,
      'fecha_compra': DateTime.now().toIso8601String(),
    };

    // Imprime o guarda en tu BD / Backend
    print('Ubicación de compra guardada: $datosUbicacion');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¡Ubicación Registrada!'),
        content: Text(
          'Se guardó el punto de entrega para tu compra:\n\n'
          '📍 Dirección:\n$_direccion\n\n'
          '🌐 Coordenadas:\n(${_currentPosition.latitude.toStringAsFixed(5)}, ${_currentPosition.longitude.toStringAsFixed(5)})',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Cierra diálogo
              Navigator.pop(context, datosUbicacion); // Devuelve datos a la pantalla previa
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ubicación de Entrega'),
      ),
      body: Stack(
        children: [
          // Mapa gratuito de OpenStreetMap con flutter_map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentPosition,
              initialZoom: 14.0,
              onTap: (tapPosition, point) async {
                setState(() {
                  _currentPosition = point;
                  _isLoading = true;
                });
                await _obtenerDireccion(point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _currentPosition,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.red,
                      size: 40,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Tarjeta inferior con la dirección y el botón para guardar
          Positioned(
            bottom: 20,
            left: 15,
            right: 15,
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Colors.red, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _isLoading
                              ? const LinearProgressIndicator()
                              : Text(
                                  _direccion,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle),
                        label: const Text(
                          'Guardar Ubicación de Compra',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _isLoading ? null : _confirmarYGuardarUbicacion,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}