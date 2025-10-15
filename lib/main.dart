
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'dart:math';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await initializeDateFormatting('es', null);
  runApp(const NoticiasApp());
}

class NoticiasApp extends StatelessWidget {
  const NoticiasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'POLICÍA BOLIVIANA - MONITOREO',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(primary: Color(0xFF4A6741)),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashCheckScreen(), // Verificar si ya está logueado
        '/login': (context) => const LoginScreen(),
        '/home': (context) => const BarraPrincipal(),
      },
    );
  }
}

// Pantalla de verificación de login
class SplashCheckScreen extends StatefulWidget {
  const SplashCheckScreen({super.key});

  @override
  State<SplashCheckScreen> createState() => _SplashCheckScreenState();
}

class _SplashCheckScreenState extends State<SplashCheckScreen> {
  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    await Future.delayed(const Duration(seconds: 1));

    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final recordar = prefs.getBool('recordar') ?? false;

    // DEBUG
    print('🔍 SPLASH - isLoggedIn: $isLoggedIn');
    print('🔍 SPLASH - recordar: $recordar');

    if (mounted) {
      if (isLoggedIn && recordar) {
        Navigator.of(context).pushReplacementNamed('/home');
      } else {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2D4A2B),
              Color(0xFF4A6741),
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0x4D000000),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(12),
                child: ClipOval(
                  child: Image.network(
                    'https://www.policia.bo/wp-content/uploads/2025/02/CARCANCHO-FINAL.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.shield,
                        size: 80,
                        color: Color(0xFF4A6741),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'POLICÍA BOLIVIANA',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'MONITOREO',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                  letterSpacing: 3.0,
                ),
              ),
              const SizedBox(height: 48),
              const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _usuarioController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _recordarContrasena = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials(); // Cargar credenciales pero SIN auto-login
  }

// Cargar credenciales guardadas para llenar los campos
  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUsuario = prefs.getString('usuario');
    final savedPassword = prefs.getString('password');
    final recordar = prefs.getBool('recordar') ?? false;

    debugPrint('🔍 CARGANDO CAMPOS - Usuario: $savedUsuario');
    debugPrint('🔍 CARGANDO CAMPOS - Password: $savedPassword');
    debugPrint('🔍 CARGANDO CAMPOS - Recordar: $recordar');

    if (recordar && savedUsuario != null && savedPassword != null) {
      setState(() {
        _usuarioController.text = savedUsuario;
        _passwordController.text = savedPassword;
        _recordarContrasena = true;
      });
      debugPrint('✅ Campos llenados automáticamente');
    }
  }
  // Función de login
  Future<void> _login() async {
    final usuario = _usuarioController.text.trim();
    final password = _passwordController.text.trim();

    if (usuario.isEmpty || password.isEmpty) {
      _showErrorDialog('Por favor, complete todos los campos');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Buscar usuario en Firestore
      final querySnapshot = await FirebaseFirestore.instance
          .collection('login_app')
          .where('usuario', isEqualTo: usuario)
          .where('contraseña', isEqualTo: password)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        setState(() => _isLoading = false);
        _showErrorDialog('Usuario o contraseña incorrectos');
        return;
      }

      // Usuario encontrado
      final userData = querySnapshot.docs.first.data();

      // Guardar credenciales si "recordar" está activo
      final prefs = await SharedPreferences.getInstance();
      if (_recordarContrasena) {
        await prefs.setString('usuario', usuario);
        await prefs.setString('password', password);
        await prefs.setBool('recordar', true);

        // AGREGAR ESTOS PRINTS TEMPORALES
        debugPrint('✅ GUARDANDO - Usuario: $usuario');
        debugPrint('✅ GUARDANDO - Password: $password');
        debugPrint('✅ GUARDANDO - Recordar: $_recordarContrasena');
      } else {
        await prefs.remove('usuario');
        await prefs.remove('password');
        await prefs.setBool('recordar', false);

        debugPrint('❌ NO GUARDANDO porque checkbox está desactivado');
      }

      // Guardar datos del usuario
      await prefs.setString('usuario_logueado', usuario);
      await prefs.setString('nombre_completo', userData['nombre_completo'] ?? '');
      await prefs.setString('grado', userData['grado'] ?? '');
      await prefs.setString('destino', userData['destino'] ?? '');
      await prefs.setString('cargo', userData['cargo'] ?? '');
      await prefs.setBool('isLoggedIn', true);

// AGREGAR PRINT TEMPORAL
      debugPrint('✅ DATOS GUARDADOS - isLoggedIn: true');
      debugPrint('✅ DATOS GUARDADOS - recordar: $_recordarContrasena');

// Esperar un momento para asegurar que se guardó
      await Future.delayed(const Duration(milliseconds: 100));

      setState(() => _isLoading = false);

// Navegar a HomeScreen
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorDialog('Error al iniciar sesión: $e');
    }
  }

  // Mostrar diálogo de error
  void _showErrorDialog(String mensaje) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red, size: 28),
            SizedBox(width: 12),
            Text(
              'ERROR',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'CERRAR',
              style: TextStyle(color: Color(0xFF4A6741)),
            ),
          ),
        ],
      ),
    );
  }

  // Mostrar diálogo de recuperación de contraseña
  void _showRecuperarContrasenaDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: Color(0xFF4A6741), size: 28),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'RECUPERAR CONTRASEÑA',
                style: TextStyle(
                  color: Color(0xFF4A6741),
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Contáctese con el administrador para recuperar su contraseña.',
          style: TextStyle(color: Colors.white, fontSize: 16, height: 1.5),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'ENTENDIDO',
              style: TextStyle(color: Color(0xFF4A6741), fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _usuarioController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2D4A2B), // Verde olivo oscuro
              Color(0xFF4A6741), // Verde olivo
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Escudo en marco circular con sombra
                  Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x4D000000),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(12),
                    child: ClipOval(
                      child: Image.network(
                        'https://www.policia.bo/wp-content/uploads/2025/02/CARCANCHO-FINAL.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.shield,
                            size: 80,
                            color: Color(0xFF4A6741),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Texto: POLICÍA BOLIVIANA
                  const Text(
                    'POLICÍA BOLIVIANA',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 2.0,
                      shadows: [
                        Shadow(
                          color: Colors.black26,
                          offset: Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Texto: MONITOREO
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'MONITOREO',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 3.0,
                      ),
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Tarjeta de login
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x33FFFFFF),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Campo Usuario
                        TextField(
                          controller: _usuarioController,
                          style: const TextStyle(fontSize: 16, color: Colors.black),
                          decoration: InputDecoration(
                            labelText: 'Usuario',
                            labelStyle: const TextStyle(color: Color(0xFF4A6741)),
                            prefixIcon: const Icon(Icons.person, color: Color(0xFF4A6741)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4A6741)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[400]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4A6741), width: 2),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Campo Contraseña
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: const TextStyle(fontSize: 16, color: Colors.black),
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            labelStyle: const TextStyle(color: Color(0xFF4A6741)),
                            prefixIcon: const Icon(Icons.lock, color: Color(0xFF4A6741)),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: Color(0xFF4A6741),
                              ),
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4A6741)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[400]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4A6741), width: 2),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Checkbox: Recordar contraseña
                        Row(
                          children: [
                            Theme(
                              data: ThemeData(
                                unselectedWidgetColor: const Color(0xFF4A6741), // Verde cuando NO está marcado
                              ),
                              child: Checkbox(
                                value: _recordarContrasena,
                                onChanged: (value) {
                                  setState(() => _recordarContrasena = value ?? false);
                                },
                                activeColor: const Color(0xFF4A6741), // Verde cuando SÍ está marcado
                                checkColor: Colors.white, // Color del check (✓) blanco para contraste
                              ),
                            ),
                            const Text(
                              'Recordar mi contraseña',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // Botón INGRESAR
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4A6741),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 5,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                                : const Text(
                              'INGRESAR',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 2.0,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),
                        // Link: ¿Olvidaste tu contraseña?
                        TextButton(
                          onPressed: _showRecuperarContrasenaDialog,
                          child: const Text(
                            '¿Olvidaste tu contraseña?',
                            style: TextStyle(
                              color: Color(0xFF4A6741),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Versión
                  const Text(
                    'v1.0.0',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      letterSpacing: 1.0,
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
class BarraPrincipal extends StatefulWidget {
  const BarraPrincipal({super.key});

  @override
  State<BarraPrincipal> createState() => _BarraPrincipalState();
}

class _BarraPrincipalState extends State<BarraPrincipal> with TickerProviderStateMixin {
  bool _hasUnreadNoticias = false;
  bool _hasUnreadReportePreliminar = false;
  bool _hasUnreadConflictividad = false;

  // Para guardar la última fecha que vio cada sección
  DateTime? _lastViewedNoticias;
  DateTime? _lastViewedReportePreliminar;
  DateTime? _lastViewedConflictividad;

  @override
  void initState() {
    super.initState();
    _setupFirebaseMessaging();

    // Inicializar fechas y escuchar cambios
    _initializeLastViewedDates();
    _listenForNewContent();
  }

  // Inicializar las fechas de última visualización
  void _initializeLastViewedDates() {
    final now = DateTime.now();
    _lastViewedNoticias = now;
    _lastViewedReportePreliminar = now;
    _lastViewedConflictividad = now;
  }

  // Escuchar cambios en las colecciones de Firebase
  void _listenForNewContent() {
    // Escuchar noticias
    FirebaseFirestore.instance
        .collection('noticias')
        .orderBy('fecha', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty && _lastViewedNoticias != null) {
        final latestDoc = snapshot.docs.first;
        final docDate = (latestDoc['fecha'] as Timestamp).toDate();

        if (docDate.isAfter(_lastViewedNoticias!)) {
          setState(() {
            _hasUnreadNoticias = true;
          });
        }
      }
    });

    // Escuchar reporte preliminar
    FirebaseFirestore.instance
        .collection('REPORTE_PRELIMINAR')
        .orderBy('FECHA_DEL_REPORTE', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty && _lastViewedReportePreliminar != null) {
        final latestDoc = snapshot.docs.first;
        final docDate = (latestDoc['FECHA_DEL_REPORTE'] as Timestamp).toDate();

        if (docDate.isAfter(_lastViewedReportePreliminar!)) {
          setState(() {
            _hasUnreadReportePreliminar = true;
          });
        }
      }
    });

    // Escuchar Conflictividad Nacional
    FirebaseFirestore.instance
        .collection('CONFLICTIVIDAD')
        .orderBy('fecha_hora', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty && _lastViewedConflictividad != null) {
        final latestDoc = snapshot.docs.first;
        final docDate = (latestDoc['fecha_hora'] as Timestamp).toDate();

        if (docDate.isAfter(_lastViewedConflictividad!)) {
          setState(() {
            _hasUnreadConflictividad = true;
          });
        }
      }
    });
  }

  void _markAsRead(String section) {
    final now = DateTime.now();

    switch (section) {
      case 'noticias':
        setState(() {
          _hasUnreadNoticias = false;
          _lastViewedNoticias = now;
        });
        break;
      case 'reporte':
        setState(() {
          _hasUnreadReportePreliminar = false;
          _lastViewedReportePreliminar = now;
        });
        break;
      case 'conflictividad':
        setState(() {
          _hasUnreadConflictividad = false;
          _lastViewedConflictividad = now;
        });
        break;
    }
  }

  void _setupFirebaseMessaging() async {
    try {
      // Solicitar permisos
      NotificationSettings settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('✅ Permisos concedidos');

        // 🔑 Suscribirse al topic "all_users"
        await FirebaseMessaging.instance.subscribeToTopic('all_users');
        debugPrint('✅ Suscrito al topic "all_users"');

        // Token para debug
        String? token = await FirebaseMessaging.instance.getToken();
        debugPrint('🔑 FCM Token: $token');

        // 📱 Notificaciones en primer plano
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('📱 Notificación recibida: ${message.notification?.title}');

          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                backgroundColor: Colors.grey[900],
                title: Row(
                  children: [
                    const Icon(Icons.notifications, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        message.notification?.title ?? 'Nueva Notificación',
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                content: Text(
                  message.notification?.body ?? '',
                  style: const TextStyle(color: Colors.white70),
                ),
                actions: [
                  TextButton(
                    child: const Text('OK', style: TextStyle(color: Colors.orange)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            );
          }
        });
      } else {
        debugPrint('❌ Permisos denegados');
      }
    } catch (e) {
      debugPrint('❌ Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: const Text(
                'DIVISION MONITOREO Y TRATAMIENTO',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: const Text(
                'DE LA INFORMACION',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          // BOTÓN DE CERRAR SESIÓN
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: 'Cerrar sesión',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: const Color(0xFF1A1A1A),
                  title: const Text(
                    '¿Cerrar sesión?',
                    style: TextStyle(color: Colors.white),
                  ),
                  content: const Text(
                    '¿Está seguro que desea cerrar sesión?',
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('CANCELAR', style: TextStyle(color: Colors.grey)),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('CERRAR SESIÓN', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );

              if (confirm == true && mounted) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('isLoggedIn');
                await prefs.remove('usuario_logueado');
                await prefs.remove('nombre_completo');
                await prefs.remove('grado');
                await prefs.remove('destino');
                await prefs.remove('cargo');
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFFE8F5E8),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 20),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.85,
                children: [
                  DashboardImageCard(
                    title: 'NOTICIAS',
                    subtitle: 'Monitoreo de medios',
                    imageUrl: 'https://www.redyungas.com.bo/wp-content/uploads/2019/08/Vista-salas-monitoreo-sistema-BOL-110_LRZIMA20190820_0084_11.jpg',
                    color: const Color(0xFF8DB38B), // Verde claro
                    hasNotification: _hasUnreadNoticias,
                    onTap: () {
                      _markAsRead('noticias');
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NoticiasHome()),
                      );
                    },
                  ),
                  DashboardImageCard(
                    title: 'REPORTE PRELIMINAR',
                    subtitle: 'Reportes policiales',
                    imageUrl: 'https://cdn.bolivia.com/sdi/2022/04/21/felcc-detiene-12-implicados-operativo-aduana-santa-cruz-1018918-0.jpg',
                    color: const Color(0xFF6B8E6B), // Verde medio
                    hasNotification: _hasUnreadReportePreliminar,
                    onTap: () {
                      _markAsRead('reporte');
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ReportePreliminarScreen()),
                      );
                    },
                  ),
                  DashboardImageCard(
                    title: 'CONFLICTIVIDAD NACIONAL',
                    subtitle: 'Mapa de conflictos',
                    imageUrl: 'https://images.euronews.com/articles/stories/04/26/69/04/1920x1080_cmsv2_1fc5fcca-c82b-58e5-93d8-e9a917d45f41-4266904.jpg',
                    color: const Color(0xFF5A7C5A), // Verde oscuro
                    hasNotification: _hasUnreadConflictividad,
                    onTap: () {
                      _markAsRead('conflictividad');
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ConflictividadNacionalScreen()),
                      );
                    },
                  ),
                  DashboardImageCard(
                    title: 'BÚSQUEDA GENERAL',
                    subtitle: 'Buscar en todo',
                    imageUrl: 'https://imgs.search.brave.com/pKuTbsNUohnbgwTuYsWkhoREk4fFHmlCklVvlrnlW9w/rs:fit:860:0:0:0/g:ce/aHR0cHM6Ly93d3cu/aW50ZXJwb2wuaW50/L3Zhci9pbnRlcnBv/bC9zdG9yYWdlL2lt/YWdlcy9fYWxpYXNl/cy9wcmV2aWV3Lzkv/OC8zLzMvMTUzMzg5/LTItZW5nLUdCL2E5/MjE4ZjNiMDBmYy1G/b3JlbnNpY3MtRGF0/YWJhc2UuanBn',
                    color: const Color(0xFF4A6741), // Verde más oscuro
                    hasNotification: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BusquedaGeneralScreen()),
                      );
                    },
                  ),
                  DashboardImageCard(
                    title: 'VALIDACIÓN DE INFORMACIÓN',
                    subtitle: 'Documentos PDF',
                    imageUrl: 'https://media.gettyimages.com/id/185124853/photo/someone-looking-at-top-secret-files-with-magnifying-glass.jpg?s=612x612&w=0&k=20&c=EdyvgsScUGd1bDdSound8OQTq2tFtvh6k7tM7WV1VNQ=',
                    color: const Color(0xFF4A6741),
                    hasNotification: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ValidacionInformacionScreen()),
                      );
                    },
                  ),
                  DashboardImageCard(
                    title: 'ESTADÍSTICAS',
                    subtitle: 'Datos y análisis',
                    imageUrl: 'https://thumbs.dreamstime.com/b/concepto-de-juego-en-bolsa-diagramas-estad%C3%ADsticas-financieras-gr%C3%A1ficos-del-informe-colocados-la-tabla-oficina-interior-161502890.jpg?w=992',
                    color: const Color(0xFF4A6741),
                    hasNotification: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const EstadisticasScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20), // <--- Aquí lo agregas debajo
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: const Text(
                '"Disciplina, Valor y Vocación de Servicio"',
                style: TextStyle(
                  color: Color(0xFF4A6741),
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  letterSpacing: 1.1,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardImageCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final Color color;
  final bool hasNotification;
  final VoidCallback onTap;

  const DashboardImageCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.color,
    required this.hasNotification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x4D000000),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Imagen de fondo
                  Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xCC4A6741), // color.withOpacity(0.8) - Verde 80%
                            const Color(0x994A6741),
                          ],
                        ),
                      ),
                      child: const Center(
                        child: Icon(Icons.image_not_supported, color: Colors.white54, size: 40),
                      ),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xCC4A6741), // color.withOpacity(0.8) - Verde 80%
                              const Color(0x994A6741),
                            ],
                          ),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      );
                    },
                  ),

                  // Overlay gradient para legibilidad del texto
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0x1A000000), // Colors.black.withOpacity(0.1)
                          const Color(0xB3000000),
                        ],
                      ),
                    ),
                  ),

                  // Contenido de texto
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(1, 1),
                                blurRadius: 2,
                              ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(1, 1),
                                blurRadius: 2,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0x33FFFFFF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0x4DFFFFFF)),
                          ),
                          child: const Text(
                            'VER MÁS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // PUNTO ROJO DE NOTIFICACIÓN
          if (hasNotification)
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text(
                    '!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String removeDiacritics(String str) {
  const Map<String, String> accentMap = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ā': 'a', 'ą': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ę': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ī': 'i', 'į': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ō': 'o', 'ø': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ū': 'u', 'ų': 'u',
    'ñ': 'n', 'ń': 'n',
    'ç': 'c', 'ć': 'c', 'č': 'c',
    'ß': 'ss',
    'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ā': 'a', 'Ą': 'a',
    'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ę': 'e',
    'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ī': 'i', 'Į': 'i',
    'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Ō': 'o', 'Ø': 'o',
    'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ū': 'u', 'Ų': 'u',
    'Ñ': 'n', 'Ń': 'n',
    'Ç': 'c', 'Ć': 'c', 'Č': 'c',
  };

  String normalized = str.toLowerCase();
  accentMap.forEach((accented, unaccented) {
    normalized = normalized.replaceAll(accented, unaccented);
  });
  return normalized.trim();
}

class NoticiasHome extends StatelessWidget {
  const NoticiasHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Center(
          child: Text(
            'NOTICIAS MONITOREO',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BuscarNoticiasScreen()),
            ),
          )
        ],
      ),
      body: Container(
        color: const Color(0xFFD4E5D4),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // POLICIAL
            Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.60, // 85% del ancho de la pantalla
                child: DashboardCard(
                  title: 'POLICIAL',
                  icon: Icons.local_police,
                  color: const Color(0xFF3D4A1C),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NoticiasPorCategoriaScreen(
                        categoria: 'POLICIAL',
                        titulo: '🚔 NOTICIAS POLICIALES',
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // SOCIAL
            Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.60,
                child: DashboardCard(
                  title: 'SOCIAL',
                  icon: Icons.people,
                  color: const Color(0xFF3D4A1C),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NoticiasPorCategoriaScreen(
                        categoria: 'SOCIAL',
                        titulo: '👥 NOTICIAS SOCIALES',
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // POLÍTICA
            Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.60,
                child: DashboardCard(
                  title: 'POLÍTICA',
                  icon: Icons.account_balance,
                  color: const Color(0xFF3D4A1C),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NoticiasPorCategoriaScreen(
                        categoria: 'POLÍTICA',
                        titulo: '🏛️ NOTICIAS POLÍTICAS',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const DashboardCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Estos SÍ necesitan calcularse como variables
    final color08 = color.withOpacity(0.8);
    final color06 = color.withOpacity(0.6);
    final shadowColor = color.withOpacity(0.3);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color08,  // Variable calculada
              color06,  // Variable calculada
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: shadowColor,  // Variable calculada
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: Colors.white,
            width: 2.0,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0x33FFFFFF),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 40,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white,
                    width: 1.0,
                  ),
                ),
                child: const Text(
                  'VER MÁS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Nueva pantalla reutilizable con calendario
class NoticiasPorCategoriaScreen extends StatefulWidget {
  final String categoria;
  final String titulo;

  const NoticiasPorCategoriaScreen({
    super.key,
    required this.categoria,
    required this.titulo,
  });

  @override
  State<NoticiasPorCategoriaScreen> createState() =>
      _NoticiasPorCategoriaScreenState();
}

class _NoticiasPorCategoriaScreenState
    extends State<NoticiasPorCategoriaScreen> {
  DateTime? _selectedDate;
  bool _isToday = true;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Colors.white,
              onPrimary: Colors.black,
              surface: Colors.grey,
              onSurface: Colors.white,
            ),
            dialogBackgroundColor: Colors.grey[900],
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _isToday = _isSameDay(picked, DateTime.now());
      });
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  void _resetToToday() {
    setState(() {
      _selectedDate = DateTime.now();
      _isToday = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: Text(
          _isToday ? widget.titulo : '${widget.titulo} - ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.calendar_today,
              color: _isToday ? Colors.white : Colors.amber,
            ),
            onPressed: () => _selectDate(context),
            tooltip: 'Seleccionar fecha',
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de filtro activo
          if (!_isToday)
            Container(
              width: double.infinity,
              color: Color(0xFF4A6741),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '📅 Mostrando: ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _resetToToday,
                    icon: const Icon(Icons.refresh, color: Colors.amber, size: 18),
                    label: const Text(
                      'VER HOY',
                      style: TextStyle(
                        color: Colors.amber,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // Lista de noticias
          Expanded(
            child: NoticiasListView(
              categoria: widget.categoria,
              selectedDate: _selectedDate,
              showDateHeaders: _isToday,
            ),
          ),
        ],
      ),
    );
  }
}

// Widget que muestra la lista de noticias filtradas
class NoticiasListView extends StatelessWidget {
  final String categoria;
  final DateTime? selectedDate;
  final bool showDateHeaders;

  const NoticiasListView({
    super.key,
    required this.categoria,
    required this.selectedDate,
    this.showDateHeaders = true,
  });

  @override
  Widget build(BuildContext context) {
    // Crear rango de fechas para el día seleccionado
    DateTime startOfDay = DateTime(
      selectedDate!.year,
      selectedDate!.month,
      selectedDate!.day,
      0,
      0,
      0,
    );
    DateTime endOfDay = DateTime(
      selectedDate!.year,
      selectedDate!.month,
      selectedDate!.day,
      23,
      59,
      59,
    );

    Query query = FirebaseFirestore.instance
        .collection('noticias')
        .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('fecha', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('fecha', descending: true);

    // ¡Debes retornar el Container!
    return Container(
      color: const Color(0xFFD4E5D4),
      child: StreamBuilder<QuerySnapshot>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: Text(
                'No se encontraron datos',
                style: TextStyle(color: Colors.white54),
              ),
            );
          }

          final docs = snapshot.data!.docs.where((doc) {
            final cat = removeDiacritics(
                (doc['categoria'] ?? '').toString().toUpperCase());
            final target = removeDiacritics(categoria.toUpperCase());
            return cat.contains(target);
          }).toList();

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.article_outlined, size: 64, color: Colors.white54),
                  const SizedBox(height: 16),
                  Text(
                    'No hay noticias de ${categoria.toUpperCase()}\npara el ${DateFormat('dd/MM/yyyy').format(selectedDate!)}',
                    style: const TextStyle(color: Color(0xFF4A6741), fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // Si mostramos encabezados de fecha, agrupamos
          if (showDateHeaders) {
            Map<String, List<DocumentSnapshot>> noticiasPorFecha = {};
            for (final doc in docs) {
              final fechaRaw = doc['fecha'];
              DateTime? fecha;
              if (fechaRaw is Timestamp) {
                fecha = fechaRaw.toDate();
              } else if (fechaRaw is DateTime) {
                fecha = fechaRaw;
              }
              final fechaStr = fecha != null
                  ? DateFormat('dd/MM/yyyy').format(fecha)
                  : 'Sin fecha';
              noticiasPorFecha.putIfAbsent(fechaStr, () => []).add(doc);
            }

            return ListView(
              padding: const EdgeInsets.all(10),
              children: noticiasPorFecha.entries
                  .expand((entry) => [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Center(
                    child: Text(
                      ' ${entry.key}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C3A1F),
                      ),
                      textAlign: TextAlign.justify,
                    ),
                  ),
                ),
                ...entry.value.map((doc) => _buildNoticiaCard(doc)),
              ])
                  .toList(),
            );
          } else {
            // Sin encabezados de fecha
            return ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: docs.length,
              itemBuilder: (context, index) => _buildNoticiaCard(docs[index]),
            );
          }
        },
      ),
    ); // <-- cierre del return
  }

  String _cleanUrl(String url) {
    if (url.isEmpty) return '';
    url = url.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }

  Future<void> _launchUrl(String urlString) async {
    try {
      if (urlString.isEmpty) {
        debugPrint('URL vacía');
        return;
      }

      final cleanedUrl = _cleanUrl(urlString);
      debugPrint('Intentando abrir URL: $cleanedUrl');

      final uri = Uri.parse(cleanedUrl);

      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } else {
        debugPrint('No se puede abrir la URL: $cleanedUrl');
        await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
        );
      }
    } catch (e) {
      debugPrint('Error al abrir URL: $e');
    }
  }

  String _formatNoticiaForShare(Map<String, dynamic> data, DateTime? fecha) {
    final medio = data['medio']?.toString() ?? '';
    final categoria = data['categoria']?.toString() ?? '';
    final departamento = data['departamento']?.toString() ?? '';
    final contenido = data['contenido']?.toString() ?? '';
    final link = data['link']?.toString() ?? '';

    String shareText = '📰 NOTICIA - MONITOREO MEDIOS\n\n';

    if (medio.isNotEmpty) shareText += '📺 MEDIO: ${medio.toUpperCase()}\n';
    if (categoria.isNotEmpty) {
      shareText += '📂 CATEGORÍA: ${categoria.toUpperCase()}\n';
    }
    if (departamento.isNotEmpty) {
      shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    }
    if (fecha != null) {
      shareText += '📅 FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(fecha)}\n';
    }

    shareText += '\n📝 CONTENIDO:\n${contenido.toUpperCase()}\n';

    if (link.isNotEmpty) shareText += '\n🔗 ENLACE:\n$link\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  void _shareNoticia(Map<String, dynamic> data, DateTime? fecha) {
    final shareText = _formatNoticiaForShare(data, fecha);
    Share.share(shareText);
  }

  Widget _buildNoticiaCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final fechaRaw = data['fecha'];
    DateTime? fecha;
    if (fechaRaw is Timestamp) {
      fecha = fechaRaw.toDate();
    } else if (fechaRaw is DateTime) {
      fecha = fechaRaw;
    }

    return Card(
      color: const Color(0xFF2C3A1F),
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((data['medio'] ?? '').toString().isNotEmpty)
              Text(
                data['medio'].toString().toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
            if ((data['imagenUrl'] ?? '').toString().isNotEmpty)
              Transform.translate(
                offset: const Offset(-12, 0),
                child: Container(
                  width: 1000,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(0),
                    child: Image.network(
                      data['imagenUrl'],
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: 280,
                      errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.broken_image, color: Colors.white38),
                    ),
                  ),
                ),
              ),
            if ((data['categoria'] ?? '').toString().isNotEmpty)
              Text(
                data['categoria'].toString().toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
            if ((data['departamento'] ?? '').toString().isNotEmpty)
              Text(
                '📍 ${data['departamento'].toString().toUpperCase()}',
                textAlign: TextAlign.justify,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            if ((data['contenido'] ?? '').toString().isNotEmpty)
              Text(
                data['contenido'].toString().toUpperCase(),
                textAlign: TextAlign.justify,
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            // Botones centrados y abajo
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Espaciador a la izquierda
                  const SizedBox(width: 48),
                  // Botón ver noticia centrado
                  if ((data['link'] ?? '').toString().isNotEmpty)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF5A7C4A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Ver noticia completa'),
                      onPressed: () => _launchUrl(data['link'].toString()),
                    ),
                  // Botón compartir a la derecha
                  IconButton(
                    onPressed: () => _shareNoticia(data, fecha),
                    icon: const Icon(Icons.share, color: Colors.white70),
                    tooltip: 'Compartir noticia',
                  ),
                ],
              ),
            ),
            if (fecha != null)
              Container(
                alignment: Alignment.centerRight,
                child: Text(
                  DateFormat('HH:mm').format(fecha),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Pantalla de búsqueda (sin cambios)
class BuscarNoticiasScreen extends StatefulWidget {
  const BuscarNoticiasScreen({super.key});

  @override
  State<BuscarNoticiasScreen> createState() => _BuscarNoticiasScreenState();
}

class _BuscarNoticiasScreenState extends State<BuscarNoticiasScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchTerm = '';

  String _normalizeText(String text) {
    const Map<String, String> accentMap = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ā': 'a', 'ą': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ę': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ī': 'i', 'į': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ō': 'o', 'ø': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ū': 'u', 'ų': 'u',
      'ñ': 'n', 'ń': 'n',
      'ç': 'c', 'ć': 'c', 'č': 'c',
      'ß': 'ss',
      'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ā': 'a', 'Ą': 'a',
      'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ę': 'e',
      'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ī': 'i', 'Į': 'i',
      'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Ō': 'o', 'Ø': 'o',
      'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ū': 'u', 'Ų': 'u',
      'Ñ': 'n', 'Ń': 'n',
      'Ç': 'c', 'Ć': 'c', 'Č': 'c',
    };

    String normalized = text.toLowerCase();
    accentMap.forEach((accented, unaccented) {
      normalized = normalized.replaceAll(accented, unaccented);
    });
    return normalized.trim();
  }

  bool _containsSearchTerm(String text, String searchTerm) {
    if (text.isEmpty || searchTerm.isEmpty) return false;
    final normalizedText = _normalizeText(text);
    final normalizedSearchTerm = _normalizeText(searchTerm);
    return normalizedText.contains(normalizedSearchTerm);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('🔍 Buscar Noticias'),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar noticias...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _searchTerm.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchTerm = '');
                  },
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white),
                ),
              ),
              onChanged: (value) {
                setState(() => _searchTerm = value);
              },
            ),
          ),
          Expanded(
            child: _searchTerm.isEmpty
                ? const Center(
              child: Text(
                'Escribe algo para buscar noticias',
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            )
                : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('noticias')
                  .orderBy('fecha', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator());
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: Text(
                      'No se encontraron noticias',
                      style: TextStyle(color: Colors.white54, fontSize: 16),
                    ),
                  );
                }

                final docs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final titulo = (data['titulo'] ?? '').toString();
                  final contenido = (data['contenido'] ?? '').toString();
                  final categoria = (data['categoria'] ?? '').toString();
                  final medio = (data['medio'] ?? '').toString();
                  final departamento =
                  (data['departamento'] ?? '').toString();

                  return _containsSearchTerm(titulo, _searchTerm) ||
                      _containsSearchTerm(contenido, _searchTerm) ||
                      _containsSearchTerm(categoria, _searchTerm) ||
                      _containsSearchTerm(medio, _searchTerm) ||
                      _containsSearchTerm(departamento, _searchTerm);
                }).toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.white54,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No se encontraron noticias para "$_searchTerm"',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Intenta con otros términos de búsqueda',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    return _buildSearchNoticiaCard(docs[index]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _cleanUrl(String url) {
    if (url.isEmpty) return '';
    url = url.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }

  Future<void> _launchUrl(String urlString) async {
    try {
      if (urlString.isEmpty) {
        debugPrint('URL vacía');
        return;
      }

      final cleanedUrl = _cleanUrl(urlString);
      debugPrint('Intentando abrir URL: $cleanedUrl');

      final uri = Uri.parse(cleanedUrl);

      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } else {
        debugPrint('No se puede abrir la URL: $cleanedUrl');
        await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
        );
      }
    } catch (e) {
      debugPrint('Error al abrir URL: $e');
    }
  }

  String _formatNoticiaForShare(Map<String, dynamic> data, DateTime? fecha) {
    final medio = data['medio']?.toString() ?? '';
    final categoria = data['categoria']?.toString() ?? '';
    final departamento = data['departamento']?.toString() ?? '';
    final contenido = data['contenido']?.toString() ?? '';
    final link = data['link']?.toString() ?? '';

    String shareText = '📰 NOTICIA - MONITOREO MEDIOS\n\n';

    if (medio.isNotEmpty) shareText += '📺 MEDIO: ${medio.toUpperCase()}\n';
    if (categoria.isNotEmpty) {
      shareText += '📂 CATEGORÍA: ${categoria.toUpperCase()}\n';
    }
    if (departamento.isNotEmpty) {
      shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    }
    if (fecha != null) {
      shareText += '📅 FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(fecha)}\n';
    }

    shareText += '\n📝 CONTENIDO:\n${contenido.toUpperCase()}\n';

    if (link.isNotEmpty) shareText += '\n🔗 ENLACE:\n$link\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  void _shareNoticia(Map<String, dynamic> data, DateTime? fecha) {
    final shareText = _formatNoticiaForShare(data, fecha);
    Share.share(shareText);
  }

  Widget _buildSearchNoticiaCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final fechaRaw = data['fecha'];
    DateTime? fecha;
    if (fechaRaw is Timestamp) {
      fecha = fechaRaw.toDate();
    } else if (fechaRaw is DateTime) {
      fecha = fechaRaw;
    }

    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((data['medio'] ?? '').toString().isNotEmpty)
              Text(
                data['medio'].toString().toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
            if ((data['imagenUrl'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    data['imagenUrl'],
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: 280,
                    errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.broken_image, color: Colors.white38),
                  ),
                ),
              ),
            if ((data['categoria'] ?? '').toString().isNotEmpty)
              Text(
                data['categoria'].toString().toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
            if ((data['link'] ?? '').toString().isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Ver noticia completa'),
                  onPressed: () => _launchUrl(data['link'].toString()),
                ),
              ),
            if ((data['departamento'] ?? '').toString().isNotEmpty)
              Text(
                '📍 ${data['departamento'].toString().toUpperCase()}',
                textAlign: TextAlign.justify,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            if ((data['contenido'] ?? '').toString().isNotEmpty)
              Text(
                data['contenido'].toString().toUpperCase(),
                textAlign: TextAlign.justify,
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (fecha != null)
                  Text(
                    '📅 ${DateFormat('dd/MM/yyyy').format(fecha)}',
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                IconButton(
                  onPressed: () => _shareNoticia(data, fecha),
                  icon: const Icon(Icons.share, color: Colors.white70),
                  tooltip: 'Compartir noticia',
                ),
              ],
            ),
            if (fecha != null)
              Container(
                alignment: Alignment.centerRight,
                child: Text(
                  DateFormat('HH:mm').format(fecha),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

//--------------------REPORTE PRELIMINAR MODIFICADO-----------------------------
class ReportePreliminarScreen extends StatefulWidget {
  const ReportePreliminarScreen({super.key});

  @override
  State<ReportePreliminarScreen> createState() => _ReportePreliminarScreenState();
}

class _ReportePreliminarScreenState extends State<ReportePreliminarScreen> {
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _searchController = TextEditingController();
  String _searchTerm = '';

  // Función para normalizar texto (quitar acentos, convertir a minúsculas)
  String _normalizeText(String text) {
    const Map<String, String> accentMap = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ā': 'a', 'ą': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ę': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ī': 'i', 'į': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ō': 'o', 'ø': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ū': 'u', 'ų': 'u',
      'ñ': 'n', 'ń': 'n',
      'ç': 'c', 'ć': 'c', 'č': 'c',
      'ß': 'ss',
      'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ā': 'a', 'Ą': 'a',
      'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ę': 'e',
      'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ī': 'i', 'Į': 'i',
      'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Ō': 'o', 'Ø': 'o',
      'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ū': 'u', 'Ų': 'u',
      'Ñ': 'n', 'Ń': 'n',
      'Ç': 'c', 'Ć': 'c', 'Č': 'c',
    };

    String normalized = text.toLowerCase();

    accentMap.forEach((accented, unaccented) {
      normalized = normalized.replaceAll(accented, unaccented);
    });

    return normalized.trim();
  }

  // Función para verificar si el texto contiene el término de búsqueda
  bool _containsSearchTerm(String text, String searchTerm) {
    if (text.isEmpty || searchTerm.isEmpty) return false;

    final normalizedText = _normalizeText(text);
    final normalizedSearchTerm = _normalizeText(searchTerm);

    return normalizedText.contains(normalizedSearchTerm);
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Colors.orange,
              onPrimary: Colors.white,
              surface: Colors.grey,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Stream<QuerySnapshot> _getFilteredStream() {
    final startOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 23, 59, 59);

    return FirebaseFirestore.instance
        .collection('REPORTE_PRELIMINAR')
        .where('FECHA_DEL_REPORTE', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('FECHA_DEL_REPORTE', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('FECHA_DEL_REPORTE', descending: true)
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Text('REPORTE PRELIMINAR'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today, color: Colors.white),
            onPressed: () => _selectDate(context),
            tooltip: 'Seleccionar fecha',
          ),
        ],
      ),
      body: Column(
        children: [
          // Campo de búsqueda
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar en reportes preliminares...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _searchTerm.isNotEmpty && _searchTerm != ' '
                    ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchTerm = '');
                  },
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white),
                ),
              ),
              onChanged: (value) {
                setState(() => _searchTerm = value);
              },
            ),
          ),
          // Lista de reportes
          Expanded(
            child: _searchTerm.isNotEmpty && _searchTerm != ' '
                ? _buildSearchResults()
                : _buildDateFiltered(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('REPORTE_PRELIMINAR')
          .orderBy('FECHA_DEL_REPORTE', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData) {
          return const Center(
            child: Text(
              'No se encontraron reportes',
              style: TextStyle(color: Colors.white54, fontSize: 16),
            ),
          );
        }

        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final detalleHecho = (data['DETALLE_DEL_HECHO'] ?? '').toString();
          final lugar = (data['LUGAR'] ?? '').toString();
          final naturalezaHecho = (data['NATURALEZA_DEL_HECHO'] ?? '').toString();
          final fuenteInformacion = (data['FUENTE_DE_LA_INFORMACION'] ?? '').toString();
          final fechaHoraHecho = (data['FECHA_Y_HORA_DEL_HECHO'] ?? '').toString();

          return _containsSearchTerm(detalleHecho, _searchTerm) ||
              _containsSearchTerm(lugar, _searchTerm) ||
              _containsSearchTerm(naturalezaHecho, _searchTerm) ||
              _containsSearchTerm(fuenteInformacion, _searchTerm) ||
              _containsSearchTerm(fechaHoraHecho, _searchTerm);
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.search_off,
                  size: 64,
                  color: Colors.white54,
                ),
                const SizedBox(height: 16),
                Text(
                  'No se encontraron reportes para "$_searchTerm"',
                  style: const TextStyle(color: Colors.white54, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Intenta con otros términos de búsqueda',
                  style: TextStyle(color: Colors.white38, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            return ReportePreliminarCard(data: data);
          },
        );
      },
    );
  }

  Widget _buildDateFiltered() {
    return StreamBuilder<QuerySnapshot>(
      stream: _getFilteredStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.assignment_outlined,
                  color: Colors.white54,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  'No hay reportes preliminares para el ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                  style: const TextStyle(color: Colors.white54, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final data = doc.data() as Map<String, dynamic>;
            return ReportePreliminarCard(data: data);
          },
        );
      },
    );
  }
}

// ------------------CLASE REPORTE PRELIMINAR---------------------
class ReportePreliminarCard extends StatefulWidget {
  final Map<String, dynamic> data;

  const ReportePreliminarCard({super.key, required this.data});

  @override
  State<ReportePreliminarCard> createState() => _ReportePreliminarCardState();
}

class _ReportePreliminarCardState extends State<ReportePreliminarCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final detalleHecho = data['DETALLE_DEL_HECHO']?.toString() ?? '';
    final fechaHoraHecho = data['FECHA_Y_HORA_DEL_HECHO']?.toString() ?? '';
    final fechaReporteRaw = data['FECHA_DEL_REPORTE'];
    final fotos = data['FOTOS']?.toString() ?? '';
    final fuenteInformacion = data['FUENTE_DE_LA_INFORMACION']?.toString() ?? '';
    final lugar = data['LUGAR']?.toString() ?? '';
    final naturalezaHecho = data['NATURALEZA_DEL_HECHO']?.toString() ?? '';

    // Convertir fecha del reporte
    DateTime? fechaReporte;
    if (fechaReporteRaw is Timestamp) {
      fechaReporte = fechaReporteRaw.toDate();
    } else if (fechaReporteRaw is DateTime) {
      fechaReporte = fechaReporteRaw;
    }

    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header con naturaleza del hecho
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.red[800],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[800]!, width: 1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      naturalezaHecho.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Información básica (sin fuente de información)
            _buildInfoRow(Icons.location_on, 'LUGAR', lugar),
            const SizedBox(height: 8),
            _buildInfoRow(Icons.access_time, 'FECHA Y HORA DEL HECHO', fechaHoraHecho),

            if (fechaReporte != null) ...[
              const SizedBox(height: 8),
              _buildInfoRow(
                  Icons.today,
                  'FECHA DEL REPORTE',
                  DateFormat('dd/MM/yyyy HH:mm').format(fechaReporte)
              ),
            ],

            const SizedBox(height: 12),

            // Detalle del hecho
            const Text(
              'DETALLE DEL HECHO:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[600]!, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    detalleHecho.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.justify,
                    maxLines: _isExpanded ? null : 4,
                    overflow: _isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                  ),
                  if (detalleHecho.length > 200) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isExpanded = !_isExpanded;
                        });
                      },
                      child: Text(
                        _isExpanded ? 'Ver menos' : 'Ver más',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Fotos si existen (ahora centradas)
            if (fotos.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'FOTOS:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              _buildPhotosSection(fotos),
            ],

            // Fuente de información DESPUÉS de las fotos
            if (fuenteInformacion.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildInfoRow(Icons.source, 'FUENTE DE INFORMACIÓN', fuenteInformacion),
            ],
            Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(top: 8),
              child: IconButton(
                onPressed: () => _shareReporte(widget.data),
                icon: const Icon(Icons.share, color: Colors.white70),
                tooltip: 'Compartir reporte',
              ),
            ),
          ],
        ),
      ),
    );
  }
  String _formatReporteForShare(Map<String, dynamic> data) {
    final naturalezaHecho = data['NATURALEZA_DEL_HECHO']?.toString() ?? '';
    final lugar = data['LUGAR']?.toString() ?? '';
    final fechaHoraHecho = data['FECHA_Y_HORA_DEL_HECHO']?.toString() ?? '';
    final detalleHecho = data['DETALLE_DEL_HECHO']?.toString() ?? '';
    final fuenteInformacion = data['FUENTE_DE_LA_INFORMACION']?.toString() ?? '';
    final fechaReporteRaw = data['FECHA_DEL_REPORTE'];

    DateTime? fechaReporte;
    if (fechaReporteRaw is Timestamp) {
      fechaReporte = fechaReporteRaw.toDate();
    } else if (fechaReporteRaw is DateTime) {
      fechaReporte = fechaReporteRaw;
    }

    String shareText = '📋 REPORTE PRELIMINAR\n\n';

    if (naturalezaHecho.isNotEmpty) shareText += '⚠️ NATURALEZA: ${naturalezaHecho.toUpperCase()}\n';
    if (lugar.isNotEmpty) shareText += '📍 LUGAR: ${lugar.toUpperCase()}\n';
    if (fechaHoraHecho.isNotEmpty) shareText += '🕐 FECHA/HORA HECHO: ${fechaHoraHecho.toUpperCase()}\n';
    if (fechaReporte != null) shareText += '📅 FECHA REPORTE: ${DateFormat('dd/MM/yyyy HH:mm').format(fechaReporte)}\n';

    shareText += '\n📝 DETALLE DEL HECHO:\n${detalleHecho.toUpperCase()}\n';

    if (fuenteInformacion.isNotEmpty) shareText += '\n📡 FUENTE: ${fuenteInformacion.toUpperCase()}\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  void _shareReporte(Map<String, dynamic> data) {
    final shareText = _formatReporteForShare(data);
    Share.share(shareText);
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 13),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white70,
                  ),
                ),
                TextSpan(
                  text: value.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotosSection(String fotosUrls) {
    // Separar múltiples URLs si están separadas por comas o espacios
    final urls = fotosUrls
        .split(RegExp(r'[,\s]+'))
        .where((url) => url.trim().isNotEmpty)
        .map((url) => url.trim())
        .toList();

    if (urls.isEmpty) return const SizedBox.shrink();

    return Center(  // Centrar toda la sección de fotos
      child: SizedBox(
        height: 120,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          shrinkWrap: true,  // Para que solo tome el espacio necesario
          itemCount: urls.length,
          itemBuilder: (context, index) {
            return Container(
              margin: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: GestureDetector(
                  onTap: () => _showImageDialog(context, urls[index]),
                  child: Image.network(
                    urls[index],
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 120,
                      height: 120,
                      color: Colors.grey[800],
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image, color: Colors.white38, size: 32),
                          SizedBox(height: 4),
                          Text(
                            'Error al cargar imagen',
                            style: TextStyle(color: Colors.white38, fontSize: 10),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        width: 120,
                        height: 120,
                        color: Colors.grey[800],
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showImageDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Container(
                      padding: const EdgeInsets.all(20),
                      color: Colors.grey[900],
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.broken_image, color: Colors.white38, size: 48),
                          SizedBox(height: 8),
                          Text(
                            'No se pudo cargar la imagen',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 20,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ConflictividadNacionalScreen extends StatefulWidget {
  const ConflictividadNacionalScreen({super.key});

  @override
  State<ConflictividadNacionalScreen> createState() => _ConflictividadNacionalScreenState();
}

class _ConflictividadNacionalScreenState extends State<ConflictividadNacionalScreen>
    with SingleTickerProviderStateMixin {
  DateTime _selectedDate = DateTime.now();
  late TabController _tabController;
  String? _selectedDepartment;
  List<QueryDocumentSnapshot> _selectedDepartmentData = [];

  // Variables para polígonos departamentales
  Map<String, List<LatLng>> _departmentPolygons = {};

  // Variable para controlar el zoom actual
  double _currentZoom = 6.0;
  final double _zoomThreshold = 7.0; // Umbral para cambiar entre vistas

  // Controller del mapa
  late MapController _mapController;

  @override
  void initState() {
    super.initState();
    // Inicializar el controller del mapa
    _mapController = MapController();
    // Cargar polígonos al iniciar
    loadDepartmentPolygons().then((polygons) {
      setState(() {
        _departmentPolygons = polygons;
      });
    });
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Función para hacer zoom a una ubicación específica
  void _zoomToLocation(LatLng location, {double zoom = 15.0}) {
    _mapController.move(location, zoom);
  }

  // Función para cargar el GeoJSON de assets
  Future<Map<String, List<LatLng>>> loadDepartmentPolygons() async {
    final geojsonStr = await rootBundle.loadString('assets/bolivia_departments.json');
    final geojson = json.decode(geojsonStr);

    Map<String, List<LatLng>> departmentPolygons = {};

    for (final feature in geojson['features']) {
      final nombre = feature['properties']['nom_dep'] ?? feature['properties']['NOM_DEP'] ?? '';
      final coordinates = feature['geometry']['coordinates'];

      // MultiPolygon: [ [ [ [lon, lat], ... ], ... ] ]
      List<LatLng> polygonPoints = [];
      for (final polygon in coordinates) {
        for (final ring in polygon) {
          for (final point in ring) {
            polygonPoints.add(LatLng(point[1], point[0])); // LatLng(lat, lon)
          }
        }
      }
      departmentPolygons[nombre.toUpperCase()] = polygonPoints;
    }

    return departmentPolygons;
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Colors.green,
              onPrimary: Colors.white,
              surface: Colors.grey,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Stream<QuerySnapshot> _getFilteredStream() {
    final startOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 23, 59, 59);

    return FirebaseFirestore.instance
        .collection('CONFLICTIVIDAD')
        .where('fecha_hora', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('fecha_hora', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .limit(100)
        .snapshots();
  }

  Color _getDepartmentColor(String departamento) {
    switch (departamento.toUpperCase()) {
      case 'LA PAZ':
        return const Color(0xFF2E7D32);
      case 'COCHABAMBA':
        return const Color(0xFF1976D2);
      case 'SANTA CRUZ':
        return const Color(0xFFD32F2F);
      case 'ORURO':
        return const Color(0xFFFF9800);
      case 'POTOSÍ':
        return const Color(0xFF7B1FA2);
      case 'TARIJA':
        return const Color(0xFF388E3C);
      case 'CHUQUISACA':
        return const Color(0xFF1565C0);
      case 'BENI':
        return const Color(0xFFE64A19);
      case 'PANDO':
        return const Color(0xFF00796B);
      default:
        return const Color(0xFF424242);
    }
  }

  // Función para obtener color de actitud
  Color _getActitudColor(String actitud) {
    switch (actitud.toLowerCase()) {
      case 'agresiva':
        return Colors.red;
      case 'pacifica':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // Función para obtener color de proyección
  Color _getProyeccionColor(String proyeccion) {
    switch (proyeccion.toLowerCase()) {
      case 'inicio':
        return Colors.amber;
      case 'en desarrollo':
        return Colors.orange;
      case 'conclusion':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  List<Polygon> _getDepartmentPolygons() {
    return _departmentPolygons.entries.map((entry) {
      final department = entry.key;
      final points = entry.value;
      final color = _getDepartmentColor(department);

      return Polygon(
        points: points,
        color: color.withOpacity(0.3),
        borderColor: color,
        borderStrokeWidth: 2.0,
      );
    }).toList();
  }

  // Función que determina qué marcadores mostrar basado en el zoom actual
  List<Marker> _getCurrentMarkers(Map<String, List<QueryDocumentSnapshot>> conflictividadData, List<QueryDocumentSnapshot> allDocs) {
    if (_currentZoom <= _zoomThreshold) {
      return _getDepartmentMarkers(conflictividadData);
    } else {
      return _getIndividualMarkers(allDocs);
    }
  }

  // Marcadores departamentales para vista lejana
  List<Marker> _getDepartmentMarkers(Map<String, List<QueryDocumentSnapshot>> conflictividadData) {
    final departmentCenters = {
      'LA PAZ': LatLng(-16.5, -68.15),
      'COCHABAMBA': LatLng(-17.4, -66.15),
      'SANTA CRUZ': LatLng(-17.8, -63.18),
      'ORURO': LatLng(-17.97, -67.1),
      'POTOSÍ': LatLng(-19.58, -65.75),
      'TARIJA': LatLng(-21.53, -64.73),
      'CHUQUISACA': LatLng(-19.03, -65.26),
      'BENI': LatLng(-14.83, -64.9),
      'PANDO': LatLng(-11.03, -68.77),
    };

    return departmentCenters.entries.where((entry) {
      return conflictividadData.containsKey(entry.key);
    }).map((entry) {
      final department = entry.key;
      final center = entry.value;
      final conflictsCount = conflictividadData[department]?.length ?? 0;
      final color = _getDepartmentColor(department);

      return Marker(
        point: center,
        width: 80,
        height: 80,
        child: GestureDetector(
          onTap: () {
            setState(() {
              _selectedDepartment = department;
              _selectedDepartmentData = conflictividadData[department] ?? [];
            });
            _showDepartmentConflicts();
          },
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Center(
                  child: Text(
                    conflictsCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  department,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  // Marcadores individuales para vista cercana
  List<Marker> _getIndividualMarkers(List<QueryDocumentSnapshot> allDocs) {
    List<Marker> markers = [];

    for (final doc in allDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final departamento = (data['departamento'] ?? '').toString().toUpperCase();

      // Obtener coordenadas
      final latitud = data['latitud'];
      final longitud = data['longitud'];

      // Validar que las coordenadas existan y sean válidas
      if (latitud != null && longitud != null) {
        double? lat, lng;

        // Convertir a double si es necesario
        if (latitud is String) {
          lat = double.tryParse(latitud);
        } else if (latitud is num) {
          lat = latitud.toDouble();
        }

        if (longitud is String) {
          lng = double.tryParse(longitud);
        } else if (longitud is num) {
          lng = longitud.toDouble();
        }

        // Solo crear marcador si las coordenadas son válidas
        if (lat != null && lng != null && lat != 0 && lng != 0) {
          final actitud = data['actitud']?.toString() ?? '';
          final color = actitud.toLowerCase() == 'agresiva'
              ? Colors.red
              : _getDepartmentColor(departamento);
          final markerLocation = LatLng(lat, lng);

          markers.add(
            Marker(
              point: markerLocation,
              width: 40,
              height: 40,
              child: GestureDetector(
                onTap: () => _showIndividualConflictPopup(data, departamento, markerLocation),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    actitud.toLowerCase() == 'agresiva'
                        ? Icons.warning
                        : Icons.location_on,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          );
        }
      }
    }

    return markers;
  }

  // Mostrar popup individual
  void _showIndividualConflictPopup(Map<String, dynamic> data, String departamento, LatLng location) {
    final sector = data['sector']?.toString() ?? 'Sin sector';
    final detalle = data['detalle']?.toString() ?? 'Sin detalle';
    final demanda = data['demanda']?.toString() ?? 'Sin demanda';
    final actitud = data['actitud']?.toString() ?? 'Sin actitud';
    final lugar = data['lugar']?.toString() ?? 'Sin lugar específico';
    final proyeccion = data['proyeccion']?.toString() ?? 'Sin proyección';
    final medida = data['medida']?.toString() ?? 'Sin medida';
    final fechaHoraRaw = data['fecha_hora'];

    DateTime? fechaHora;
    if (fechaHoraRaw is Timestamp) {
      fechaHora = fechaHoraRaw.toDate();
    } else if (fechaHoraRaw is DateTime) {
      fechaHora = fechaHoraRaw;
    }

    final color = _getDepartmentColor(departamento);
    final actitudColor = _getActitudColor(actitud);
    final proyeccionColor = _getProyeccionColor(proyeccion);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                departamento,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (fechaHora != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withOpacity(0.5)),
                ),
                child: Text(
                  DateFormat('HH:mm').format(fechaHora),
                  style: const TextStyle(
                    color: Colors.lightBlue,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: proyeccionColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: proyeccionColor.withOpacity(0.5)),
                  ),
                  child: Text(
                    proyeccion.toUpperCase(),
                    style: TextStyle(
                      color: proyeccionColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: actitudColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: actitudColor.withOpacity(0.5)),
                  ),
                  child: Text(
                    actitud.toUpperCase(),
                    style: TextStyle(
                      color: actitudColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildPopupInfoRow(Icons.place, 'LUGAR', lugar.toUpperCase(), Colors.red),
            const SizedBox(height: 8),
            _buildPopupInfoRow(Icons.business, 'SECTOR', sector.toUpperCase(), Colors.amber),
            const SizedBox(height: 8),
            _buildPopupInfoRow(Icons.block, 'MEDIDA', medida.toUpperCase(), Colors.purple),
            const SizedBox(height: 8),
            _buildPopupInfoRow(Icons.description, 'DETALLE', detalle.toUpperCase(), Colors.lightBlue),
            const SizedBox(height: 8),
            _buildPopupInfoRow(Icons.campaign, 'DEMANDA', demanda.toUpperCase(), Colors.orange),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _zoomToLocation(location, zoom: 15.0);
            },
            child: Text(
              'VER EN MAPA',
              style: TextStyle(color: color),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'CERRAR',
              style: TextStyle(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopupInfoRow(IconData icon, String title, String content, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                content,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDepartmentConflicts() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.4,
        minChildSize: 0.2,
        maxChildSize: 0.8,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Color(0xFF1A1A1A),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey[600],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: _getDepartmentColor(_selectedDepartment ?? ''),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _selectedDepartment ?? '',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getDepartmentColor(_selectedDepartment ?? '').withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_selectedDepartmentData.length} conflictos',
                              style: TextStyle(
                                color: _getDepartmentColor(_selectedDepartment ?? ''),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _selectedDepartmentData.length,
                    itemBuilder: (context, index) {
                      final doc = _selectedDepartmentData[index];
                      final data = doc.data() as Map<String, dynamic>;
                      return _buildCompactConflictCard(data);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCompactConflictCard(Map<String, dynamic> data) {
    final sector = data['sector']?.toString() ?? '';
    final detalle = data['detalle']?.toString() ?? '';
    final demanda = data['demanda']?.toString() ?? '';
    final actitud = data['actitud']?.toString() ?? '';
    final lugar = data['lugar']?.toString() ?? '';
    final proyeccion = data['proyeccion']?.toString() ?? '';
    final medida = data['medida']?.toString() ?? '';
    final fechaHoraRaw = data['fecha_hora'];

    DateTime? fechaHora;
    if (fechaHoraRaw is Timestamp) {
      fechaHora = fechaHoraRaw.toDate();
    } else if (fechaHoraRaw is DateTime) {
      fechaHora = fechaHoraRaw;
    }

    final actitudColor = _getActitudColor(actitud);
    final proyeccionColor = _getProyeccionColor(proyeccion);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: actitud.toLowerCase() == 'agresiva'
                ? Colors.red.withOpacity(0.5)
                : Colors.grey[700]!
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: proyeccionColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: proyeccionColor.withOpacity(0.5)),
                ),
                child: Text(
                  proyeccion.toUpperCase(),
                  style: TextStyle(
                    color: proyeccionColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: actitudColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0x801E88E5)),
                ),
                child: Text(
                  actitud.toUpperCase(),
                  style: TextStyle(
                    color: actitudColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              if (fechaHora != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x330000FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x801E88E5)),
                  ),
                  child: Text(
                    DateFormat('HH:mm').format(fechaHora),
                    style: const TextStyle(
                      color: Colors.lightBlue,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          if (lugar.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildCompactInfoRow(Icons.place, 'LUGAR', lugar, Colors.red),
          ],
          if (sector.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildCompactInfoRow(Icons.business, 'SECTOR', sector, Colors.amber),
          ],
          if (medida.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildCompactInfoRow(Icons.block, 'MEDIDA', medida, Colors.purple),
          ],
          if (detalle.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildCompactInfoRow(Icons.description, 'DETALLE', detalle, Colors.lightBlue),
          ],
          if (demanda.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildCompactInfoRow(Icons.campaign, 'DEMANDA', demanda, Colors.orange),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactInfoRow(IconData icon, String title, String content, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                content.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(0xFF4A6741),
        title: const Text('RP-25 NACIONAL'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today, color: Colors.white),
            onPressed: () => _selectDate(context),
            tooltip: 'Seleccionar fecha',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.green,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'LISTA'),
            Tab(text: 'MAPA'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Lista
          StreamBuilder<QuerySnapshot>(
            stream: _getFilteredStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.report_problem_outlined,
                        color: Colors.white54,
                        size: 64,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No hay reportes de conflictividad para el ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                        style: const TextStyle(color: Colors.white54, fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              }

              final Map<String, List<QueryDocumentSnapshot>> conflictividadPorDepartamento = {};
              for (final doc in snapshot.data!.docs) {
                final data = doc.data() as Map<String, dynamic>;
                final departamento = (data['departamento'] ?? '').toString().toUpperCase();
                conflictividadPorDepartamento.putIfAbsent(departamento, () => []).add(doc);
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: conflictividadPorDepartamento.length,
                itemBuilder: (context, index) {
                  final entry = conflictividadPorDepartamento.entries.elementAt(index);
                  final departamento = entry.key;
                  final reportes = entry.value;

                  return Column(
                    children: reportes.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return ConflictividadCard(
                        departamento: departamento,
                        data: data,
                      );
                    }).toList(),
                  );
                },
              );
            },
          ),
          // Tab 2: Mapa
          StreamBuilder<QuerySnapshot>(
            stream: _getFilteredStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              List<QueryDocumentSnapshot> allDocs = [];
              final Map<String, List<QueryDocumentSnapshot>> conflictividadPorDepartamento = {};

              if (snapshot.hasData) {
                allDocs = snapshot.data!.docs;
                for (final doc in allDocs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final departamento = (data['departamento'] ?? '').toString().toUpperCase();
                  conflictividadPorDepartamento.putIfAbsent(departamento, () => []).add(doc);
                }
              }

              return FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(-16.2902, -63.5887), // Centro de Bolivia
                  initialZoom: 6.0,
                  minZoom: 5.0,
                  maxZoom: 18.0,
                  onPositionChanged: (position, hasGesture) {
                    // Solo actualizar la variable sin setState para evitar parpadeo
                    final newZoom = position.zoom;
                    final shouldShowDepartmentMarkers = newZoom <= _zoomThreshold;
                    final currentlyShowingDepartment = _currentZoom <= _zoomThreshold;

                    // Solo hacer setState si cambia el tipo de marcadores
                    if (shouldShowDepartmentMarkers != currentlyShowingDepartment) {
                      setState(() {
                        _currentZoom = newZoom;
                      });
                    } else {
                      _currentZoom = newZoom;
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.monitoreo.app_noticias',
                  ),
                  PolygonLayer(
                    polygons: _getDepartmentPolygons(),
                  ),
                  MarkerLayer(
                    markers: _getCurrentMarkers(conflictividadPorDepartamento, allDocs),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ConflictividadCard mejorada
class ConflictividadCard extends StatefulWidget {
  final String departamento;
  final Map<String, dynamic> data;

  const ConflictividadCard({
    super.key,
    required this.departamento,
    required this.data,
  });

  @override
  State<ConflictividadCard> createState() => _ConflictividadCardState();
}

class _ConflictividadCardState extends State<ConflictividadCard> {
  bool _isExpanded = false;

  Color _getDepartmentColor(String departamento) {
    switch (departamento.toUpperCase()) {
      case 'LA PAZ':
        return const Color(0xFF2E7D32);
      case 'COCHABAMBA':
        return const Color(0xFF1976D2);
      case 'SANTA CRUZ':
        return const Color(0xFFD32F2F);
      case 'ORURO':
        return const Color(0xFFFF9800);
      case 'POTOSÍ':
        return const Color(0xFF7B1FA2);
      case 'TARIJA':
        return const Color(0xFF388E3C);
      case 'CHUQUISACA':
        return const Color(0xFF1565C0);
      case 'BENI':
        return const Color(0xFFE64A19);
      case 'PANDO':
        return const Color(0xFF00796B);
      default:
        return const Color(0xFF424242);
    }
  }

  // Función para obtener color de actitud
  Color _getActitudColor(String actitud) {
    switch (actitud.toLowerCase()) {
      case 'agresiva':
        return const Color(0xFFD32F2F); // Rojo más intenso
      case 'pacifica':
        return const Color(0xFF388E3C); // Verde más intenso
      default:
        return const Color(0xFF616161); // Gris oscuro
    }
  }

// Función para obtener color de proyección
  Color _getProyeccionColor(String proyeccion) {
    switch (proyeccion.toLowerCase()) {
      case 'inicio':
        return const Color(0xFFF57C00); // Ámbar oscuro
      case 'en desarrollo':
        return const Color(0xFFBF360C);
      case 'conclusion':
        return const Color(0xFF388E3C); // Verde oscuro
      default:
        return const Color(0xFF616161); // Gris oscuro
    }
  }

  @override
  Widget build(BuildContext context) {
    final sector = widget.data['sector']?.toString() ?? '';
    final detalle = widget.data['detalle']?.toString() ?? '';
    final demanda = widget.data['demanda']?.toString() ?? '';
    final actitud = widget.data['actitud']?.toString() ?? '';
    final lugar = widget.data['lugar']?.toString() ?? '';
    final proyeccion = widget.data['proyeccion']?.toString() ?? '';
    final medida = widget.data['medida']?.toString() ?? '';
    final fechaHoraRaw = widget.data['fecha_hora'];

    DateTime? fechaHora;
    if (fechaHoraRaw is Timestamp) {
      fechaHora = fechaHoraRaw.toDate();
    } else if (fechaHoraRaw is DateTime) {
      fechaHora = fechaHoraRaw;
    }

    final departmentColor = _getDepartmentColor(widget.departamento);
    final actitudColor = _getActitudColor(actitud);
    final proyeccionColor = _getProyeccionColor(proyeccion);

    // Verificar si hay textos largos para mostrar el botón expandir
    final hasLongTexts = detalle.length > 150 || demanda.length > 150;

    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: actitud.toLowerCase() == 'agresiva'
              ? Colors.red.withOpacity(0.5)
              : Colors.transparent,
          width: 2,
        ),
      ),
      elevation: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: departmentColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                        actitud.toLowerCase() == 'agresiva'
                            ? Icons.warning
                            : Icons.location_on,
                        color: Colors.white,
                        size: 24
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.departamento,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    if (fechaHora != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0x4DFFFFFF)),
                        ),
                        child: Text(
                          DateFormat('HH:mm').format(fechaHora),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: proyeccionColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white, width: 2.0),
                      ),
                      child: Text(
                        proyeccion.isNotEmpty ? proyeccion.toUpperCase() : 'SIN PROYECCIÓN',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: actitudColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white, width: 2.0),
                      ),
                      child: Text(
                        actitud.isNotEmpty ? actitud.toUpperCase() : 'SIN ACTITUD',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lugar.isNotEmpty) ...[
                  _buildInfoSection(
                    icon: Icons.place,
                    title: 'LUGAR',
                    content: lugar.toUpperCase(),
                    color: Colors.red,
                    isExpanded: _isExpanded,
                  ),
                  const SizedBox(height: 12),
                ],
                if (sector.isNotEmpty) ...[
                  _buildInfoSection(
                    icon: Icons.business,
                    title: 'SECTOR',
                    content: sector.toUpperCase(),
                    color: Colors.amber,
                    isExpanded: _isExpanded,
                  ),
                  const SizedBox(height: 12),
                ],
                if (medida.isNotEmpty) ...[
                  _buildInfoSection(
                    icon: Icons.block,
                    title: 'MEDIDA',
                    content: medida.toUpperCase(),
                    color: Colors.purple,
                    isExpanded: _isExpanded,
                  ),
                  const SizedBox(height: 12),
                ],
                if (detalle.isNotEmpty) ...[
                  _buildInfoSection(
                    icon: Icons.description,
                    title: 'DETALLE',
                    content: detalle.toUpperCase(),
                    color: Colors.lightBlue,
                    isExpanded: _isExpanded,
                  ),
                  const SizedBox(height: 12),
                ],
                if (demanda.isNotEmpty) ...[
                  _buildInfoSection(
                    icon: Icons.campaign,
                    title: 'DEMANDA',
                    content: demanda.toUpperCase(),
                    color: Colors.orange,
                    isExpanded: _isExpanded,
                  ),
                  const SizedBox(height: 12),
                ],
                // Fila inferior con botones
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (hasLongTexts)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _isExpanded = !_isExpanded;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: departmentColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: departmentColor.withOpacity(0.5)),
                          ),
                          child: Text(
                            _isExpanded ? 'Ver menos' : 'Ver más',
                            style: TextStyle(
                              color: departmentColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(),
                    IconButton(
                      onPressed: () => _shareConflictividad(widget.departamento, widget.data),
                      icon: const Icon(Icons.share, color: Colors.white70),
                      tooltip: 'Compartir conflicto',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatConflictividadForShare(String departamento, Map<String, dynamic> data) {
    final sector = data['sector']?.toString() ?? '';
    final detalle = data['detalle']?.toString() ?? '';
    final demanda = data['demanda']?.toString() ?? '';
    final actitud = data['actitud']?.toString() ?? '';
    final lugar = data['lugar']?.toString() ?? '';
    final proyeccion = data['proyeccion']?.toString() ?? '';
    final medida = data['medida']?.toString() ?? '';
    final fechaHoraRaw = data['fecha_hora'];
    final latitud = data['latitud']?.toString() ?? '';
    final longitud = data['longitud']?.toString() ?? '';

    DateTime? fechaHora;
    if (fechaHoraRaw is Timestamp) {
      fechaHora = fechaHoraRaw.toDate();
    } else if (fechaHoraRaw is DateTime) {
      fechaHora = fechaHoraRaw;
    }

    String shareText = '🗺️ CONFLICTIVIDAD NACIONAL\n\n';

    shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    if (lugar.isNotEmpty) shareText += '📌 LUGAR: ${lugar.toUpperCase()}\n';
    if (latitud.isNotEmpty && longitud.isNotEmpty) shareText += '🌐 COORDENADAS:  $latitud,$longitud\n';
    if (sector.isNotEmpty) shareText += '🏢 SECTOR: ${sector.toUpperCase()}\n';
    if (medida.isNotEmpty) shareText += '🚫 MEDIDA: ${medida.toUpperCase()}\n';
    if (fechaHora != null) shareText += '📅 FECHA/HORA: ${DateFormat('dd/MM/yyyy HH:mm').format(fechaHora)}\n';

    shareText += '\n📊 ESTADO\n';
    if (proyeccion.isNotEmpty) shareText += '📈 PROYECCIÓN: ${proyeccion.toUpperCase()}\n';
    if (actitud.isNotEmpty) shareText += '⚡ ACTITUD: ${actitud.toUpperCase()}\n';

    if (detalle.isNotEmpty) shareText += '\n📝 DETALLE:\n${detalle.toUpperCase()}\n';
    if (demanda.isNotEmpty) shareText += '\n📢 DEMANDA:\n${demanda.toUpperCase()}\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  void _shareConflictividad(String departamento, Map<String, dynamic> data) {
    final shareText = _formatConflictividadForShare(departamento, data);
    Share.share(shareText);
  }

  Widget _buildInfoSection({
    required IconData icon,
    required String title,
    required String content,
    required Color color,
    required bool isExpanded,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                content,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  height: 1.4,
                ),
                textAlign: TextAlign.justify,
                maxLines: isExpanded ? null : 3,
                overflow: isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

////--------CLASE BUSQUEDA GENERAL--------/////
class BusquedaGeneralScreen extends StatefulWidget {
  const BusquedaGeneralScreen({super.key});

  @override
  State<BusquedaGeneralScreen> createState() => _BusquedaGeneralScreenState();
}

class _BusquedaGeneralScreenState extends State<BusquedaGeneralScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchTerm = '';
  bool _isSearching = false;
  List<SearchResult> _searchResults = [];

  // Función para normalizar texto
  String _normalizeText(String text) {
    const Map<String, String> accentMap = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ā': 'a', 'ą': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ę': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ī': 'i', 'į': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ō': 'o', 'ø': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ū': 'u', 'ų': 'u',
      'ñ': 'n', 'ń': 'n',
      'ç': 'c', 'ć': 'c', 'č': 'c',
      'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ā': 'a', 'Ą': 'a',
      'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ę': 'e',
      'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ī': 'i', 'Į': 'i',
      'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Ō': 'o', 'Ø': 'o',
      'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ū': 'u', 'Ų': 'u',
      'Ñ': 'n', 'Ń': 'n',
      'Ç': 'c', 'Ć': 'c', 'Č': 'c',
    };

    String normalized = text.toLowerCase();
    accentMap.forEach((accented, unaccented) {
      normalized = normalized.replaceAll(accented, unaccented);
    });
    return normalized.trim();
  }

  bool _containsSearchTerm(String text, String searchTerm) {
    if (text.isEmpty || searchTerm.isEmpty) return false;
    final normalizedText = _normalizeText(text);
    final normalizedSearchTerm = _normalizeText(searchTerm);
    return normalizedText.contains(normalizedSearchTerm);
  }

  Future<void> _performSearch(String searchTerm) async {
    if (searchTerm.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchResults = [];
    });

    try {
      // Búsquedas paralelas en las 4 colecciones
      final futures = await Future.wait([
        _searchNoticias(searchTerm),
        _searchReportes(searchTerm),
        _searchConflictividad(searchTerm),
        _searchValidacion(searchTerm), // NUEVO
      ]);

      // Combinar resultados
      List<SearchResult> allResults = [];
      allResults.addAll(futures[0]);
      allResults.addAll(futures[1]);
      allResults.addAll(futures[2]);
      allResults.addAll(futures[3]); // NUEVO

      // Ordenar por fecha (más reciente primero)
      allResults.sort((a, b) => b.fecha.compareTo(a.fecha));

      setState(() {
        _searchResults = allResults.take(50).toList();
        _isSearching = false;
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      debugPrint('Error en búsqueda: $e');
    }
  }

  Future<List<SearchResult>> _searchNoticias(String searchTerm) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('noticias')
        .orderBy('fecha', descending: true)
        .limit(200)
        .get();

    List<SearchResult> results = [];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final titulo = data['titulo']?.toString() ?? '';
      final contenido = data['contenido']?.toString() ?? '';
      final categoria = data['categoria']?.toString() ?? '';
      final medio = data['medio']?.toString() ?? '';
      final departamento = data['departamento']?.toString() ?? '';

      if (_containsSearchTerm(titulo, searchTerm) ||
          _containsSearchTerm(contenido, searchTerm) ||
          _containsSearchTerm(categoria, searchTerm) ||
          _containsSearchTerm(medio, searchTerm) ||
          _containsSearchTerm(departamento, searchTerm)) {

        final fechaRaw = data['fecha'];
        DateTime fecha = DateTime.now();
        if (fechaRaw is Timestamp) {
          fecha = fechaRaw.toDate();
        }

        results.add(SearchResult(
          tipo: 'NOTICIA',
          titulo: titulo.isNotEmpty ? titulo : contenido.substring(0, min(50, contenido.length)),
          fecha: fecha,
          departamento: departamento,
          data: data,
          color: Colors.blue,
          icon: Icons.newspaper,
        ));
      }
    }
    return results;
  }

  Future<List<SearchResult>> _searchReportes(String searchTerm) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('REPORTE_PRELIMINAR')
        .orderBy('FECHA_DEL_REPORTE', descending: true)
        .limit(200)
        .get();

    List<SearchResult> results = [];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final detalle = data['DETALLE_DEL_HECHO']?.toString() ?? '';
      final lugar = data['LUGAR']?.toString() ?? '';
      final naturaleza = data['NATURALEZA_DEL_HECHO']?.toString() ?? '';
      final fuente = data['FUENTE_DE_LA_INFORMACION']?.toString() ?? '';

      if (_containsSearchTerm(detalle, searchTerm) ||
          _containsSearchTerm(lugar, searchTerm) ||
          _containsSearchTerm(naturaleza, searchTerm) ||
          _containsSearchTerm(fuente, searchTerm)) {

        final fechaRaw = data['FECHA_DEL_REPORTE'];
        DateTime fecha = DateTime.now();
        if (fechaRaw is Timestamp) {
          fecha = fechaRaw.toDate();
        }

        results.add(SearchResult(
          tipo: 'REPORTE PRELIMINAR',
          titulo: naturaleza.isNotEmpty ? naturaleza : detalle.substring(0, min(50, detalle.length)),
          fecha: fecha,
          departamento: lugar,
          data: data,
          color: Colors.orange,
          icon: Icons.assignment,
        ));
      }
    }
    return results;
  }

  Future<List<SearchResult>> _searchConflictividad(String searchTerm) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('CONFLICTIVIDAD')
        .orderBy('fecha_hora', descending: true)
        .limit(200)
        .get();

    List<SearchResult> results = [];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final sector = data['sector']?.toString() ?? '';
      final detalle = data['detalle']?.toString() ?? '';
      final demanda = data['demanda']?.toString() ?? '';
      final departamento = data['departamento']?.toString() ?? '';

      if (_containsSearchTerm(sector, searchTerm) ||
          _containsSearchTerm(detalle, searchTerm) ||
          _containsSearchTerm(demanda, searchTerm) ||
          _containsSearchTerm(departamento, searchTerm)) {

        final fechaRaw = data['fecha_hora'];
        DateTime fecha = DateTime.now();
        if (fechaRaw is Timestamp) {
          fecha = fechaRaw.toDate();
        }

        results.add(SearchResult(
          tipo: 'CONFLICTIVIDAD',
          titulo: sector.isNotEmpty ? sector : detalle.substring(0, min(50, detalle.length)),
          fecha: fecha,
          departamento: departamento,
          data: data,
          color: Colors.green,
          icon: Icons.map,
        ));
      }
    }
    return results;
  }

  // NUEVO: Búsqueda de documentos de validación
  Future<List<SearchResult>> _searchValidacion(String searchTerm) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('VALIDACION_INFORMACION')
        .orderBy('fecha_subida', descending: true)
        .limit(200)
        .get();

    List<SearchResult> results = [];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final titulo = data['titulo']?.toString() ?? '';
      final descripcion = data['descripcion']?.toString() ?? '';
      final categoria = data['categoria']?.toString() ?? '';
      final departamento = data['departamento']?.toString() ?? 'NACIONAL';

      if (_containsSearchTerm(titulo, searchTerm) ||
          _containsSearchTerm(descripcion, searchTerm) ||
          _containsSearchTerm(categoria, searchTerm) ||
          _containsSearchTerm(departamento, searchTerm)) {

        final fechaRaw = data['fecha_subida'];
        DateTime fecha = DateTime.now();
        if (fechaRaw is Timestamp) {
          fecha = fechaRaw.toDate();
        }

        results.add(SearchResult(
          tipo: 'VALIDACIÓN',
          titulo: titulo.isNotEmpty ? titulo : 'Documento sin título',
          fecha: fecha,
          departamento: departamento,
          data: data,
          color: Colors.purple,
          icon: Icons.description,
        ));
      }
    }
    return results;
  }

  Widget _buildHighlightedText(String text, String searchTerm) {
    if (searchTerm.isEmpty) {
      return Text(text, style: const TextStyle(color: Colors.white));
    }

    final normalizedText = _normalizeText(text);
    final normalizedSearchTerm = _normalizeText(searchTerm);

    List<TextSpan> spans = [];
    int start = 0;

    while (start < text.length) {
      final index = normalizedText.indexOf(normalizedSearchTerm, start);
      if (index == -1) {
        spans.add(TextSpan(
          text: text.substring(start),
          style: const TextStyle(color: Colors.white),
        ));
        break;
      }

      if (index > start) {
        spans.add(TextSpan(
          text: text.substring(start, index),
          style: const TextStyle(color: Colors.white),
        ));
      }

      spans.add(TextSpan(
        text: text.substring(index, index + searchTerm.length),
        style: const TextStyle(
          backgroundColor: Colors.yellow,
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ));

      start = index + searchTerm.length;
    }

    return RichText(text: TextSpan(children: spans));
  }

  void _showDetailDialog(SearchResult result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(result.icon, color: result.color, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                result.tipo,
                style: TextStyle(
                  color: result.color,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Container(
          constraints: const BoxConstraints(maxHeight: 400),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: _buildDetailContent(result),
            ),
          ),
        ),
        actions: [
          if (result.tipo == 'VALIDACIÓN') ...[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _openPDF(result.data['url_pdf'], result.data['titulo']);
              },
              child: Text('VER PDF', style: TextStyle(color: result.color)),
            ),
          ],
          TextButton(
            onPressed: () => _shareResult(result),
            child: Text('COMPARTIR', style: TextStyle(color: result.color)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('CERRAR', style: TextStyle(color: result.color)),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDetailContent(SearchResult result) {
    switch (result.tipo) {
      case 'NOTICIA':
        return _buildNoticiaDetail(result);
      case 'REPORTE PRELIMINAR':
        return _buildReporteDetail(result);
      case 'CONFLICTIVIDAD':
        return _buildConflictividadDetail(result);
      case 'VALIDACIÓN':
        return _buildValidacionDetail(result); // NUEVO
      default:
        return [];
    }
  }

  List<Widget> _buildNoticiaDetail(SearchResult result) {
    final data = result.data;
    return [
      Text('FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(result.fecha)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 8),
      if (data['medio']?.toString().isNotEmpty == true) ...[
        Text('MEDIO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['medio'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['categoria']?.toString().isNotEmpty == true) ...[
        Text('CATEGORÍA:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['categoria'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['departamento']?.toString().isNotEmpty == true) ...[
        Text('DEPARTAMENTO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['departamento'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['contenido']?.toString().isNotEmpty == true) ...[
        Text('CONTENIDO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['contenido'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['link']?.toString().isNotEmpty == true) ...[
        Text('ENLACE:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        SelectableText(
          data['link'].toString(),
          style: TextStyle(color: Colors.blue[300], fontSize: 13, decoration: TextDecoration.underline),
        ),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _buildReporteDetail(SearchResult result) {
    final data = result.data;
    return [
      Text('FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(result.fecha)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 8),
      if (data['NATURALEZA_DEL_HECHO']?.toString().isNotEmpty == true) ...[
        Text('NATURALEZA:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['NATURALEZA_DEL_HECHO'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['LUGAR']?.toString().isNotEmpty == true) ...[
        Text('LUGAR:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['LUGAR'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['DETALLE_DEL_HECHO']?.toString().isNotEmpty == true) ...[
        Text('DETALLE:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['DETALLE_DEL_HECHO'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['FUENTE_DE_LA_INFORMACION']?.toString().isNotEmpty == true) ...[
        Text('FUENTE:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['FUENTE_DE_LA_INFORMACION'].toString().toUpperCase(), _searchTerm),
      ],
    ];
  }

  List<Widget> _buildConflictividadDetail(SearchResult result) {
    final data = result.data;
    return [
      Text('FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(result.fecha)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 8),
      if (data['departamento']?.toString().isNotEmpty == true) ...[
        Text('DEPARTAMENTO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['departamento'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['lugar']?.toString().isNotEmpty == true) ...[
        Text('LUGAR:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['lugar'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['sector']?.toString().isNotEmpty == true) ...[
        Text('SECTOR:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['sector'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['medida']?.toString().isNotEmpty == true) ...[
        Text('MEDIDA:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['medida'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['proyeccion']?.toString().isNotEmpty == true) ...[
        Text('PROYECCIÓN:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['proyeccion'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['actitud']?.toString().isNotEmpty == true) ...[
        Text('ACTITUD:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['actitud'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['detalle']?.toString().isNotEmpty == true) ...[
        Text('DETALLE:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['detalle'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['demanda']?.toString().isNotEmpty == true) ...[
        Text('DEMANDA:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['demanda'].toString().toUpperCase(), _searchTerm),
      ],
    ];
  }

  // NUEVO: Detalle de validación
  List<Widget> _buildValidacionDetail(SearchResult result) {
    final data = result.data;
    return [
      Text('FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(result.fecha)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 8),
      if (data['categoria']?.toString().isNotEmpty == true) ...[
        Text('CATEGORÍA:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['categoria'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['departamento']?.toString().isNotEmpty == true &&
          data['departamento']?.toString() != 'NACIONAL') ...[
        Text('DEPARTAMENTO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['departamento'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['titulo']?.toString().isNotEmpty == true) ...[
        Text('TÍTULO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['titulo'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['descripcion']?.toString().isNotEmpty == true) ...[
        Text('DESCRIPCIÓN:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        _buildHighlightedText(data['descripcion'].toString().toUpperCase(), _searchTerm),
        const SizedBox(height: 8),
      ],
      if (data['tamano_mb'] != null) ...[
        Text('TAMAÑO:', style: TextStyle(color: result.color, fontWeight: FontWeight.bold)),
        Text(
          '${data['tamano_mb']} MB',
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ],
    ];
  }

  // NUEVO: Metodo para abrir pdf
  void _openPDF(String url, String titulo) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PDFViewerScreen(pdfUrl: url, titulo: titulo),
      ),
    );
  }

  String _formatNoticiaForShare(Map<String, dynamic> data, DateTime? fecha) {
    final medio = data['medio']?.toString() ?? '';
    final categoria = data['categoria']?.toString() ?? '';
    final departamento = data['departamento']?.toString() ?? '';
    final contenido = data['contenido']?.toString() ?? '';
    final link = data['link']?.toString() ?? '';

    String shareText = '📰 NOTICIA - MONITOREO MEDIOS\n\n';

    if (medio.isNotEmpty) shareText += '📺 MEDIO: ${medio.toUpperCase()}\n';
    if (categoria.isNotEmpty) shareText += '📂 CATEGORÍA: ${categoria.toUpperCase()}\n';
    if (departamento.isNotEmpty) shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    if (fecha != null) shareText += '📅 FECHA: ${DateFormat('dd/MM/yyyy HH:mm').format(fecha)}\n';

    shareText += '\n📝 CONTENIDO:\n${contenido.toUpperCase()}\n';

    if (link.isNotEmpty) shareText += '\n🔗 ENLACE:\n$link\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  String _formatReporteForShare(Map<String, dynamic> data) {
    final naturalezaHecho = data['NATURALEZA_DEL_HECHO']?.toString() ?? '';
    final lugar = data['LUGAR']?.toString() ?? '';
    final fechaHoraHecho = data['FECHA_Y_HORA_DEL_HECHO']?.toString() ?? '';
    final detalleHecho = data['DETALLE_DEL_HECHO']?.toString() ?? '';
    final fuenteInformacion = data['FUENTE_DE_LA_INFORMACION']?.toString() ?? '';
    final fechaReporteRaw = data['FECHA_DEL_REPORTE'];

    DateTime? fechaReporte;
    if (fechaReporteRaw is Timestamp) {
      fechaReporte = fechaReporteRaw.toDate();
    } else if (fechaReporteRaw is DateTime) {
      fechaReporte = fechaReporteRaw;
    }

    String shareText = '📋 REPORTE PRELIMINAR\n\n';

    if (naturalezaHecho.isNotEmpty) shareText += '⚠️ NATURALEZA: ${naturalezaHecho.toUpperCase()}\n';
    if (lugar.isNotEmpty) shareText += '📍 LUGAR: ${lugar.toUpperCase()}\n';
    if (fechaHoraHecho.isNotEmpty) shareText += '🕐 FECHA/HORA HECHO: ${fechaHoraHecho.toUpperCase()}\n';
    if (fechaReporte != null) shareText += '📅 FECHA REPORTE: ${DateFormat('dd/MM/yyyy HH:mm').format(fechaReporte)}\n';

    shareText += '\n📝 DETALLE DEL HECHO:\n${detalleHecho.toUpperCase()}\n';

    if (fuenteInformacion.isNotEmpty) shareText += '\n📡 FUENTE: ${fuenteInformacion.toUpperCase()}\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  String _formatConflictividadForShare(String departamento, Map<String, dynamic> data) {
    final lugar = data['lugar']?.toString() ?? '';
    final sector = data['sector']?.toString() ?? '';
    final medida = data['medida']?.toString() ?? '';
    final proyeccion = data['proyeccion']?.toString() ?? '';
    final actitud = data['actitud']?.toString() ?? '';
    final detalle = data['detalle']?.toString() ?? '';
    final demanda = data['demanda']?.toString() ?? '';
    final fechaHoraRaw = data['fecha_hora'];

    DateTime? fechaHora;
    if (fechaHoraRaw is Timestamp) {
      fechaHora = fechaHoraRaw.toDate();
    } else if (fechaHoraRaw is DateTime) {
      fechaHora = fechaHoraRaw;
    }

    String shareText = '🗺️ CONFLICTIVIDAD NACIONAL\n\n';

    shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    if (lugar.isNotEmpty) shareText += '📌 LUGAR: ${lugar.toUpperCase()}\n';
    if (sector.isNotEmpty) shareText += '🏢 SECTOR: ${sector.toUpperCase()}\n';
    if (medida.isNotEmpty) shareText += '🚫 MEDIDA: ${medida.toUpperCase()}\n';
    if (fechaHora != null) shareText += '📅 FECHA/HORA: ${DateFormat('dd/MM/yyyy HH:mm').format(fechaHora)}\n';

    shareText += '\n📊 ESTADO\n';
    if (proyeccion.isNotEmpty) shareText += '📈 PROYECCIÓN: ${proyeccion.toUpperCase()}\n';
    if (actitud.isNotEmpty) shareText += '⚡ ACTITUD: ${actitud.toUpperCase()}\n';

    if (detalle.isNotEmpty) shareText += '\n📝 DETALLE:\n${detalle.toUpperCase()}\n';
    if (demanda.isNotEmpty) shareText += '\n📢 DEMANDA:\n${demanda.toUpperCase()}\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  // NUEVO: Formatear validación para compartir
  String _formatValidacionForShare(Map<String, dynamic> data) {
    final titulo = data['titulo']?.toString() ?? '';
    final descripcion = data['descripcion']?.toString() ?? '';
    final categoria = data['categoria']?.toString() ?? '';
    final departamento = data['departamento']?.toString() ?? 'NACIONAL';
    final url = data['url_pdf']?.toString() ?? '';
    final fechaRaw = data['fecha_subida'];

    String fechaStr = '';
    if (fechaRaw is Timestamp) {
      fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(fechaRaw.toDate());
    }

    String shareText = '📄 DOCUMENTO DE VALIDACIÓN\n\n';

    shareText += '📋 TÍTULO: ${titulo.toUpperCase()}\n';
    if (categoria.isNotEmpty) shareText += '📂 CATEGORÍA: ${categoria.toUpperCase()}\n';
    if (departamento != 'NACIONAL') shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    if (fechaStr.isNotEmpty) shareText += '📅 FECHA: $fechaStr\n';
    if (descripcion.isNotEmpty) shareText += '\n📝 DESCRIPCIÓN:\n${descripcion.toUpperCase()}\n';
    if (url.isNotEmpty) shareText += '\n🔗 ENLACE AL DOCUMENTO:\n$url\n';

    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    return shareText;
  }

  void _shareResult(SearchResult result) {
    switch (result.tipo) {
      case 'NOTICIA':
        final fechaRaw = result.data['fecha'];
        DateTime? fecha;
        if (fechaRaw is Timestamp) {
          fecha = fechaRaw.toDate();
        }
        Share.share(_formatNoticiaForShare(result.data, fecha));
        break;
      case 'REPORTE PRELIMINAR':
        Share.share(_formatReporteForShare(result.data));
        break;
      case 'CONFLICTIVIDAD':
        Share.share(_formatConflictividadForShare(result.departamento, result.data));
        break;
      case 'VALIDACIÓN':
        Share.share(_formatValidacionForShare(result.data));
        break;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Text('BÚSQUEDA GENERAL'),
      ),
      body: Column(
        children: [
          // Campo de búsqueda
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar en noticias, reportes, conflictividad y validación...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _searchTerm.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchTerm = '');
                    _performSearch('');
                  },
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white),
                ),
              ),
              onChanged: (value) {
                setState(() => _searchTerm = value);
                if (value.length >= 2) {
                  _performSearch(value);
                } else {
                  setState(() => _searchResults = []);
                }
              },
            ),
          ),

          // Contador de resultados
          if (_searchTerm.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.white54, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Buscando: "$_searchTerm" - ${_searchResults.length} resultados',
                    style: const TextStyle(color: Colors.white54, fontSize: 14),
                  ),
                ],
              ),
            ),

          // Resultados
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _searchTerm.isEmpty
                ? const Center(
              child: Text(
                'Escribe al menos 2 caracteres para buscar',
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            )
                : _searchResults.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.search_off, size: 64, color: Colors.white54),
                  const SizedBox(height: 16),
                  Text(
                    'No se encontraron resultados para "$_searchTerm"',
                    style: const TextStyle(color: Colors.white54, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _searchResults.length,
              itemBuilder: (context, index) {
                final result = _searchResults[index];
                return SearchResultCard(
                  result: result,
                  searchTerm: _searchTerm,
                  onTap: () => _showDetailDialog(result),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ====== CLASE DE RESULTADO DE BÚSQUEDA ======
class SearchResult {
  final String tipo;
  final String titulo;
  final DateTime fecha;
  final String departamento;
  final Map<String, dynamic> data;
  final Color color;
  final IconData icon;

  SearchResult({
    required this.tipo,
    required this.titulo,
    required this.fecha,
    required this.departamento,
    required this.data,
    required this.color,
    required this.icon,
  });
}

// ====== TARJETA DE RESULTADO ======
class SearchResultCard extends StatelessWidget {
  final SearchResult result;
  final String searchTerm;
  final VoidCallback onTap;

  const SearchResultCard({
    super.key,
    required this.result,
    required this.searchTerm,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con tipo y fecha
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: result.color.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(result.icon, color: result.color, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          result.tipo,
                          style: TextStyle(
                            color: result.color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    DateFormat('dd/MM/yyyy HH:mm').format(result.fecha),
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Título/Contenido
              Text(
                result.titulo.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 8),

              // Departamento
              if (result.departamento.isNotEmpty && result.departamento != 'NACIONAL')
                Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.white54, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      result.departamento.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 12),

              // Botón Ver detalles
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Ver detalles',
                    style: TextStyle(
                      color: result.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: result.color,
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Clase principal ValidacionInformacionScreen - SOLO LECTURA
class ValidacionInformacionScreen extends StatefulWidget {
  const ValidacionInformacionScreen({super.key});

  @override
  State<ValidacionInformacionScreen> createState() => _ValidacionInformacionScreenState();
}

class _ValidacionInformacionScreenState extends State<ValidacionInformacionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchTerm = '';

  // Función para normalizar texto (igual que en tu código existente)
  String _normalizeText(String text) {
    const Map<String, String> accentMap = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ā': 'a', 'ą': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ę': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ī': 'i', 'į': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ō': 'o', 'ø': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ū': 'u', 'ų': 'u',
      'ñ': 'n', 'ń': 'n', 'ç': 'c', 'ć': 'c', 'č': 'c',
      'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ā': 'a', 'Ą': 'a',
      'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ę': 'e',
      'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ī': 'i', 'Į': 'i',
      'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Ō': 'o', 'Ø': 'o',
      'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ū': 'u', 'Ų': 'u',
      'Ñ': 'n', 'Ń': 'n', 'Ç': 'c', 'Ć': 'c', 'Č': 'c',
    };

    String normalized = text.toLowerCase();
    accentMap.forEach((accented, unaccented) {
      normalized = normalized.replaceAll(accented, unaccented);
    });
    return normalized.trim();
  }

  bool _containsSearchTerm(String text, String searchTerm) {
    if (text.isEmpty || searchTerm.isEmpty) return false;
    final normalizedText = _normalizeText(text);
    final normalizedSearchTerm = _normalizeText(searchTerm);
    return normalizedText.contains(normalizedSearchTerm);
  }

  // Función para abrir PDF
  void _openPDF(String url, String titulo) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PDFViewerScreen(pdfUrl: url, titulo: titulo),
      ),
    );
  }

  // Función para compartir PDF
  void _sharePDF(Map<String, dynamic> data) {
    final titulo = data['titulo'] ?? '';
    final descripcion = data['descripcion'] ?? '';
    final categoria = data['categoria'] ?? '';
    final departamento = data['departamento'] ?? '';
    final url = data['url_pdf'] ?? '';
    final fechaRaw = data['fecha_subida'];

    String fechaStr = '';
    if (fechaRaw is Timestamp) {
      fechaStr = DateFormat('dd/MM/yyyy').format(fechaRaw.toDate());
    }

    String shareText = '📄 DOCUMENTO DE VALIDACIÓN\n\n';
    shareText += '📋 TÍTULO: ${titulo.toUpperCase()}\n';
    if (categoria.isNotEmpty) shareText += '📂 CATEGORÍA: ${categoria.toUpperCase()}\n';
    if (departamento.isNotEmpty && departamento != 'NACIONAL') {
      shareText += '📍 DEPARTAMENTO: ${departamento.toUpperCase()}\n';
    }
    if (descripcion.isNotEmpty) shareText += '📝 DESCRIPCIÓN: ${descripcion.toUpperCase()}\n';
    if (fechaStr.isNotEmpty) shareText += '📅 FECHA: $fechaStr\n';
    shareText += '\n🔗 ENLACE AL DOCUMENTO:\n$url\n';
    shareText += '\n──────────────────\n';
    shareText += 'Compartido desde App Monitoreo';

    Share.share(shareText);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Text(
          'VALIDACIÓN DE INFORMACIÓN',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Campo de búsqueda
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar documentos de validación...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _searchTerm.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchTerm = '');
                  },
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white54),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white),
                ),
              ),
              onChanged: (value) {
                setState(() => _searchTerm = value);
              },
            ),
          ),

          // Lista de documentos
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('VALIDACION_INFORMACION')
                  .orderBy('fecha_subida', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 16),
                        Text(
                          'Cargando documentos...',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          color: Colors.white54,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No hay documentos de validación disponibles',
                          style: TextStyle(color: Colors.white54, fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Los documentos se cargan desde el sistema administrativo',
                          style: TextStyle(color: Colors.white38, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                // Filtrar documentos según búsqueda
                final docs = _searchTerm.isEmpty
                    ? snapshot.data!.docs
                    : snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final titulo = data['titulo']?.toString() ?? '';
                  final descripcion = data['descripcion']?.toString() ?? '';
                  final categoria = data['categoria']?.toString() ?? '';
                  final departamento = data['departamento']?.toString() ?? '';

                  return _containsSearchTerm(titulo, _searchTerm) ||
                      _containsSearchTerm(descripcion, _searchTerm) ||
                      _containsSearchTerm(categoria, _searchTerm) ||
                      _containsSearchTerm(departamento, _searchTerm);
                }).toList();

                if (docs.isEmpty && _searchTerm.isNotEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.search_off, size: 64, color: Colors.white54),
                        const SizedBox(height: 16),
                        Text(
                          'No se encontraron documentos para "$_searchTerm"',
                          style: const TextStyle(color: Colors.white54, fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Intenta con otros términos de búsqueda',
                          style: TextStyle(color: Colors.white38, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return ValidacionDocumentCard(
                      data: data,
                      onOpenPDF: () => _openPDF(data['url_pdf'], data['titulo']),
                      onShare: () => _sharePDF(data),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Tarjeta para mostrar documentos - VERSION SIMPLIFICADA
class ValidacionDocumentCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onOpenPDF;
  final VoidCallback onShare;

  const ValidacionDocumentCard({
    super.key,
    required this.data,
    required this.onOpenPDF,
    required this.onShare,
  });

  // Función auxiliar para convertir String o Number a double
  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final titulo = data['titulo']?.toString() ?? 'Sin título';
    final descripcion = data['descripcion']?.toString() ?? '';
    final categoria = data['categoria']?.toString() ?? 'GENERAL';
    final departamento = data['departamento']?.toString() ?? 'NACIONAL';
    final fechaRaw = data['fecha_subida'];
    final tamanoMB = _parseDouble(data['tamano_mb']) ?? 0.0;

    DateTime? fechaSubida;
    if (fechaRaw is Timestamp) {
      fechaSubida = fechaRaw.toDate();
    }

    // Color por categoría
    Color getCategoriaColor(String cat) {
      switch (cat.toUpperCase()) {
        case 'VALIDACIÓN':
          return const Color(0xFF4A6741);
        case 'INFORME':
          return Colors.blue[700]!;
        case 'ANÁLISIS':
          return Colors.orange[700]!;
        case 'REPORTE':
          return Colors.purple[700]!;
        default:
          return Colors.grey[700]!;
      }
    }

    final categoriaColor = getCategoriaColor(categoria);

    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onOpenPDF,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con categoría y fecha
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: categoriaColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: categoriaColor.withOpacity(0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.picture_as_pdf,
                          color: Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          categoria.toUpperCase(),
                          style: TextStyle(
                            color: categoriaColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (fechaSubida != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.withOpacity(0.5)),
                      ),
                      child: Text(
                        DateFormat('dd/MM/yyyy').format(fechaSubida),
                        style: const TextStyle(
                          color: Colors.lightBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              // Título del documento
              Text(
                titulo.toUpperCase(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.3,
                  letterSpacing: 0.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 8),

              // Descripción si existe
              if (descripcion.isNotEmpty) ...[
                Text(
                  descripcion.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white70,
                    height: 1.3,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.justify,
                ),
                const SizedBox(height: 12),
              ],

              // Información adicional
              Row(
                children: [
                  if (departamento != 'NACIONAL') ...[
                    const Icon(Icons.location_on, color: Colors.white54, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      departamento.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                  const Icon(Icons.insert_drive_file, color: Colors.white54, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    tamanoMB > 0 ? '${tamanoMB.toStringAsFixed(1)} MB' : 'PDF',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(width: 16),
                  if (fechaSubida != null) ...[
                    const Icon(Icons.access_time, color: Colors.white54, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('HH:mm').format(fechaSubida),
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 16),

              // Botones de acción
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.share, size: 18, color: Colors.white70),
                    label: const Text(
                      'COMPARTIR',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: onOpenPDF,
                    icon: const Icon(Icons.visibility, size: 18),
                    label: const Text(
                      'VER PDF',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: categoriaColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Pantalla para visualizar PDF - VERSION CON flutter_pdfview
class PDFViewerScreen extends StatefulWidget {
  final String pdfUrl;
  final String titulo;

  const PDFViewerScreen({
    super.key,
    required this.pdfUrl,
    required this.titulo,
  });

  @override
  State<PDFViewerScreen> createState() => _PDFViewerScreenState();
}

class _PDFViewerScreenState extends State<PDFViewerScreen> {
  String? localPath;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _downloadAndDisplayPDF();
  }

  Future<void> _downloadAndDisplayPDF() async {
    try {
      final response = await http.get(Uri.parse(widget.pdfUrl));

      if (response.statusCode == 200) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}.pdf');
        await file.writeAsBytes(response.bodyBytes);

        setState(() {
          localPath = file.path;
          _isLoading = false;
        });
      } else {
        throw Exception('Error al descargar PDF: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _error = 'Error al cargar el documento: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: Text(
          widget.titulo.toUpperCase(),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              Share.share(
                '📄 ${widget.titulo.toUpperCase()}\n\n🔗 Documento: ${widget.pdfUrl}\n\n──────────────────\nCompartido desde App Monitoreo',
              );
            },
            tooltip: 'Compartir documento',
          ),
        ],
      ),
      body: _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                'ERROR AL CARGAR EL DOCUMENTO',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _isLoading = true;
                  });
                  _downloadAndDisplayPDF();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('REINTENTAR'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4A6741),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      )
          : _isLoading
          ? Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: Color(0xFF4A6741),
                strokeWidth: 3,
              ),
              SizedBox(height: 20),
              Text(
                'DESCARGANDO DOCUMENTO...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Esto puede tomar unos momentos',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      )
          : localPath != null
          ? PDFView(
        filePath: localPath!,
        enableSwipe: true,
        swipeHorizontal: false,
        autoSpacing: false,
        pageFling: true,
        pageSnap: true,
        defaultPage: 0,
        fitPolicy: FitPolicy.BOTH,
        preventLinkNavigation: false,
        onRender: (pages) {
          // PDF cargado exitosamente
        },
        onError: (error) {
          setState(() {
            _error = 'Error al mostrar el PDF';
          });
        },
        onPageError: (page, error) {
          setState(() {
            _error = 'Error en la página $page';
          });
        },
      )
          : const Center(
        child: Text(
          'Error: No se pudo cargar el documento',
          style: TextStyle(color: Colors.white70),
        ),
      ),
    );
  }
}

class EstadisticasScreen extends StatelessWidget {
  const EstadisticasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Text(
          '📊 ESTADÍSTICAS',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        color: const Color(0xFFE8F5E8),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Tarjeta 1: Aceptación Policial
            EstadisticaCard(
              titulo: 'NIVEL DE ACEPTACIÓN POLICIAL',
              subtitulo: 'Basado en Redes Sociales',
              color: const Color(0xFF4A6741),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AceptacionPolicialDetailScreen(),
                ),
              ),
              child: const AceptacionPolicialWidget(),
            ),
            const SizedBox(height: 16),

            // Tarjeta 2: Feminicidios
            EstadisticaCard(
              titulo: 'FEMINICIDIOS',
              subtitulo: 'Casos por Departamento',
              color: const Color(0xFF8B1538),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const FeminicidiosDetailScreen(),
                ),
              ),
              child: const FeminicidiosWidget(),
            ),
            const SizedBox(height: 16),

            // Tarjeta 3: Delitos (preparada para futuros datos)
            EstadisticaCard(
              titulo: 'DELITOS REGISTRADOS',
              subtitulo: 'Próximamente',
              color: const Color(0xFF6B8E6B),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Datos de delitos en preparación'),
                    backgroundColor: Colors.orange,
                  ),
                );
              },
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.construction, size: 64, color: Colors.white54),
                    SizedBox(height: 16),
                    Text(
                      'Próximamente',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget base para las tarjetas de estadísticas
class EstadisticaCard extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  const EstadisticaCard({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.color,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 350,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withOpacity(0.9),
              color.withOpacity(0.7),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            // Cabecera
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0x33000000),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitulo,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                      letterSpacing: 0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            // Contenido (gráfico)
            Expanded(child: child),
            // Botón Ver Más
            Container(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'VER TABLA',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.0,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============== ACEPTACIÓN POLICIAL ==============

class AceptacionPolicialWidget extends StatelessWidget {
  const AceptacionPolicialWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('noticias')
          .where('categoria', isEqualTo: 'POLICIAL')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              'No hay datos disponibles',
              style: TextStyle(color: Colors.white70),
            ),
          );
        }

        int positivos = 0;
        int negativos = 0;

        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final reaccion = data['reaccion']?.toString().toLowerCase();

          if (reaccion == 'positivo') {
            positivos++;
          } else if (reaccion == 'negativo') {
            negativos++;
          }
        }

        final total = positivos + negativos;

        return DonutChartWidget(
          items: [
            ChartItem(
              label: 'Positivos',
              value: positivos.toDouble(),
              color: Colors.green,
            ),
            ChartItem(
              label: 'Negativos',
              value: negativos.toDouble(),
              color: Colors.red,
            ),
          ],
          total: total,
        );
      },
    );
  }
}

class AceptacionPolicialDetailScreen extends StatelessWidget {
  const AceptacionPolicialDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Text(
          'NIVEL DE ACEPTACIÓN POLICIAL',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => _compartirDatos(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('noticias')
            .where('categoria', isEqualTo: 'POLICIAL')
            .orderBy('fecha', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No hay datos disponibles'),
            );
          }

          // Inicializar datos por mes (solo 2025)
          Map<int, Map<String, int>> datosPorMes = {};
          for (int i = 1; i <= 12; i++) {
            datosPorMes[i] = {'positivos': 0, 'negativos': 0};
          }

          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final fechaRaw = data['fecha'];
            final reaccion = data['reaccion']?.toString().toLowerCase();

            DateTime? fecha;
            if (fechaRaw is Timestamp) {
              fecha = fechaRaw.toDate();
            } else if (fechaRaw is DateTime) {
              fecha = fechaRaw;
            }

            if (fecha == null || fecha.year != 2025) continue;

            final mes = fecha.month;

            if (reaccion == 'positivo') {
              datosPorMes[mes]!['positivos'] = (datosPorMes[mes]!['positivos'] ?? 0) + 1;
            } else if (reaccion == 'negativo') {
              datosPorMes[mes]!['negativos'] = (datosPorMes[mes]!['negativos'] ?? 0) + 1;
            }
          }

          // Calcular totales generales
          int totalPositivos = 0;
          int totalNegativos = 0;

          datosPorMes.forEach((mes, datos) {
            totalPositivos += datos['positivos'] ?? 0;
            totalNegativos += datos['negativos'] ?? 0;
          });

          final totalGeneral = totalPositivos + totalNegativos;
          final porcentajeAceptacion = totalGeneral > 0
              ? (totalPositivos / totalGeneral * 100).toStringAsFixed(1)
              : '0.0';

          return Column(
            children: [
              // Resumen
              Container(
                color: const Color(0xFF4A6741),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'BASADO EN REDES SOCIALES',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$porcentajeAceptacion%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'NIVEL DE ACEPTACIÓN',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatChip('Positivos', totalPositivos, Colors.green),
                        _buildStatChip('Negativos', totalNegativos, Colors.red),
                      ],
                    ),
                  ],
                ),
              ),
              // Tabla
              Expanded(
                child: Container(
                  color: const Color(0xFF1B3A1B), // Verde muy oscuro
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFF2D5A2D)),
                      dataRowColor: WidgetStateProperty.all(const Color(0xFF1B3A1B)),
                      columns: const [
                        DataColumn(
                          label: Text(
                            'MES',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'POSITIVOS',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'NEGATIVOS',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'TOTAL',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      rows: [
                        // Filas de meses
                        ...List.generate(12, (index) {
                          final mes = index + 1;
                          final nombreMes = _getNombreMes(mes);
                          final datos = datosPorMes[mes]!;
                          final pos = datos['positivos'] ?? 0;
                          final neg = datos['negativos'] ?? 0;
                          final total = pos + neg;

                          return DataRow(
                            cells: [
                              DataCell(Text(
                                nombreMes,
                                style: const TextStyle(color: Colors.white),
                              )),
                              DataCell(Text(
                                pos.toString(),
                                style: const TextStyle(
                                  color: Colors.greenAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              )),
                              DataCell(Text(
                                neg.toString(),
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              )),
                              DataCell(Text(
                                total.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              )),
                            ],
                          );
                        }),
                        // Fila TOTAL GENERAL
                        DataRow(
                          color: WidgetStateProperty.all(const Color(0xFF4A6741)),
                          cells: [
                            const DataCell(Text(
                              'TOTAL',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )),
                            DataCell(Text(
                              totalPositivos.toString(),
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )),
                            DataCell(Text(
                              totalNegativos.toString(),
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )),
                            DataCell(Text(
                              totalGeneral.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _getNombreMes(int mes) {
    const meses = [
      'ENERO',
      'FEBRERO',
      'MARZO',
      'ABRIL',
      'MAYO',
      'JUNIO',
      'JULIO',
      'AGOSTO',
      'SEPTIEMBRE',
      'OCTUBRE',
      'NOVIEMBRE',
      'DICIEMBRE'
    ];
    return meses[mes - 1];
  }

  Widget _buildStatChip(String label, int value, Color color) {
    return Column(
      children: [
        Text(
          value.toString(),
          style: TextStyle(
            color: color,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  void _compartirDatos(BuildContext context) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('noticias')
        .where('categoria', isEqualTo: 'POLICIAL')
        .get();

    int positivos = 0;
    int negativos = 0;

    for (var doc in snapshot.docs) {
      final data = doc.data();
      final reaccion = data['reaccion']?.toString().toLowerCase();

      if (reaccion == 'positivo') {
        positivos++;
      } else if (reaccion == 'negativo') {
        negativos++;
      }
    }

    final total = positivos + negativos;
    final porcentaje = total > 0 ? (positivos / total * 100).toStringAsFixed(1) : '0.0';

    final texto = '''
📊 NIVEL DE ACEPTACIÓN POLICIAL
Basado en Redes Sociales

✅ Nivel de Aceptación: $porcentaje%

📈 Datos:
- Positivos: $positivos
- Negativos: $negativos
- Total: $total

──────────────────
Compartido desde App Monitoreo
''';

    Share.share(texto);
  }
}

// ============== FEMINICIDIOS ==============

class FeminicidiosWidget extends StatelessWidget {
  const FeminicidiosWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('feminicidios')
          .orderBy('año', descending: true)
          .limit(1)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              'No hay datos disponibles',
              style: TextStyle(color: Colors.white70),
            ),
          );
        }

        final doc = snapshot.data!.docs.first;
        final data = doc.data() as Map<String, dynamic>;
        final departamentos = List<Map<String, dynamic>>.from(data['departamentos'] ?? []);
        final total = data['total'] ?? 0;

        final List<ChartItem> items = departamentos.map((dep) {
          return ChartItem(
            label: dep['nombre'] ?? '',
            value: (dep['casos'] ?? 0).toDouble(),
            color: _getColorForDepartamento(dep['nombre'] ?? ''),
          );
        }).toList();

        return DonutChartWidget(
          items: items,
          total: total,
        );
      },
    );
  }

  Color _getColorForDepartamento(String departamento) {
    final colores = {
      'LA PAZ': const Color(0xFFE74C3C),
      'COCHABAMBA': const Color(0xFF3498DB),
      'SANTA CRUZ': const Color(0xFF2ECC71),
      'TARIJA': const Color(0xFFF39C12),
      'CHUQUISACA': const Color(0xFF9B59B6),
      'ORURO': const Color(0xFF1ABC9C),
      'BENI': const Color(0xFFE67E22),
      'POTOSÍ': const Color(0xFF34495E),
      'PANDO': const Color(0xFF95A5A6),
    };
    return colores[departamento] ?? Colors.grey;
  }
}

class FeminicidiosDetailScreen extends StatelessWidget {
  const FeminicidiosDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B3A1B), // Fondo verde oscuro
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6741),
        title: const Center(
          child: Text(
            'FEMINICIDIOS',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold), // CAMBIAR 16 por 20
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => _compartirDatos(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('feminicidios')
            .orderBy('año', descending: true)
            .limit(1)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                'No hay datos disponibles',
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          final doc = snapshot.data!.docs.first;
          final data = doc.data() as Map<String, dynamic>;
          final fechaInicio = data['fechaInicio'] ?? '';
          final fechaFin = data['fechaFin'] ?? '';
          final departamentos = List<Map<String, dynamic>>.from(data['departamentos'] ?? []);
          final total = data['total'] ?? 0;

          return Column(
            children: [
              // Cabecera
              Container(
                color: const Color(0xFF4A6741),
                padding: const EdgeInsets.all(16),
                width: double.infinity,
                child: Column(
                  children: [
                    const Text(
                      'INDICE DE FEMINICIDIOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'DEL $fechaInicio AL $fechaFin',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'FUENTE:MINISTERIO PUBLICO',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              // Tabla
              Expanded(
                child: SingleChildScrollView(
                  child: DataTable(
                    horizontalMargin: 0, // Elimina el margen horizontal
                    columnSpacing: 0, // Elimina el espaciado entre columnas
                    dataRowMinHeight: 48,
                    dataRowMaxHeight: 48,
                    headingRowColor: WidgetStateProperty.all(const Color(0xFF4A6741)),
                    columns: const [
                      DataColumn(
                        label: Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                            child: Text(
                              'DEPARTAMENTO',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                          child: Text(
                            'CASOS',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        numeric: true,
                      ),
                    ],
                    rows: [
                      ...departamentos.asMap().entries.map((entry) {
                        final index = entry.key;
                        final dep = entry.value;
                        final isEven = index % 2 == 0;

                        return DataRow(
                          color: WidgetStateProperty.all(
                            isEven ? const Color(0xFF3A5631) : const Color(0xFF4A6741),
                          ),
                          cells: [
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                                child: Text(
                                  dep['nombre'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                                child: Text(
                                  dep['casos'].toString(),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                      // Fila TOTAL
                      DataRow(
                        color: WidgetStateProperty.all(const Color(0xFF4A6741)),
                        cells: [
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                              child: const Text(
                                'TOTAL GENERAL',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16), // Padding interno para el texto
                              child: Text(
                                total.toString(),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _compartirDatos(BuildContext context) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('feminicidios')
        .orderBy('año', descending: true)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return;

    final data = snapshot.docs.first.data();
    final fechaInicio = data['fechaInicio'] ?? '';
    final fechaFin = data['fechaFin'] ?? '';
    final departamentos = List<Map<String, dynamic>>.from(data['departamentos'] ?? []);
    final total = data['total'] ?? 0;

    String texto = '''
📊 CASOS DE TENTATIVA DE FEMINICIDIO
Del $fechaInicio al $fechaFin
Disgregado por Departamento

''';

    for (var dep in departamentos) {
      texto += '• ${dep['nombre']}: ${dep['casos']} casos\n';
    }

    texto += '\n━━━━━━━━━━━━━━━━━━━━\n';
    texto += 'TOTAL GENERAL: $total casos\n';
    texto += '\n──────────────────\n';
    texto += 'Fuente: Ministerio Público\n';
    texto += 'Compartido desde App Monitoreo';

    Share.share(texto);
  }
}

// ============== WIDGET DE GRÁFICO DE DONA ==============

class ChartItem {
  final String label;
  final double value;
  final Color color;

  ChartItem({
    required this.label,
    required this.value,
    required this.color,
  });
}

class DonutChartWidget extends StatelessWidget {
  final List<ChartItem> items;
  final int total;

  const DonutChartWidget({
    super.key,
    required this.items,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Leyenda
          Expanded(
            flex: 2,
            child: ListView.builder(
              itemCount: items.length,
              shrinkWrap: true,
              itemBuilder: (context, index) {
                final item = items[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        item.value.toInt().toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          // Gráfico
          Expanded(
            flex: 3,
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(
                painter: DonutChartPainter(items: items),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        total.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'TOTAL',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DonutChartPainter extends CustomPainter {
  final List<ChartItem> items;

  DonutChartPainter({required this.items});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final innerRadius = radius * 0.6;

    double total = items.fold(0.0, (double sum, item) => sum + item.value);
    double startAngle = -math.pi / 2;

    for (var item in items) {
      if (item.value == 0) continue;

      final sweepAngle = (item.value / total) * 2 * math.pi;

      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius - innerRadius;

      final rect = Rect.fromCircle(center: center, radius: radius - (radius - innerRadius) / 2);

      canvas.drawArc(
        rect,
        startAngle,
        sweepAngle,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}