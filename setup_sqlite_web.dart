import 'package:sqflite_common_ffi_web/setup.dart';

Future<void> main() async {
  await setupSqfliteWebBinaries();
  print('Configuracion SQLite Web terminada.');
}
