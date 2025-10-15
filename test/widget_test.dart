import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:diacritic/diacritic.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const NoticiasApp());
}

class NoticiasApp extends StatelessWidget {
  const NoticiasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NOTICIAS MONITOREO',
      theme: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF1B4332),
        ),
        scaffoldBackgroundColor: const Color(0xFF081C15),
        useMaterial3: true,
      ),
      home: const NoticiasHome(),
    );
  }
}

class NoticiasHome extends StatefulWidget {
  const NoticiasHome({super.key});

  @override
  State<NoticiasHome> createState() => _NoticiasHomeState();
}

class _NoticiasHomeState extends State<NoticiasHome> {
  String searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF1B4332),
          title: const Text(
            '📰  NOTICIAS MONITOREO',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: Color(0xFFBAD1C2),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(80),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        searchQuery = value;
                      });
                    },
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Buscar noticias...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: const Color(0xFF2D6A4F),
                      prefixIcon: const Icon(Icons.search, color: Colors.white),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const TabBar(
                  isScrollable: true,
                  labelColor: Colors.white,
                  indicatorColor: Color(0xFFBAD1C2),
                  tabs: [
                    Tab(text: 'General'),
                    Tab(text: 'Policial'),
                    Tab(text: 'Social'),
                    Tab(text: 'Política'),
                    Tab(text: 'Destacadas'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          children: [
            NoticiasScreen(searchQuery: searchQuery),
            NoticiasScreen(categoria: 'POLICIAL', searchQuery: searchQuery),
            NoticiasScreen(categoria: 'SOCIAL', searchQuery: searchQuery),
            NoticiasScreen(categoria: 'POLÍTICA', searchQuery: searchQuery),
            NoticiasDestacadasScreen(searchQuery: searchQuery),
          ],
        ),
      ),
    );
  }
}

class NoticiasScreen extends StatelessWidget {
  final String? categoria;
  final String searchQuery;
  const NoticiasScreen({super.key, this.categoria, this.searchQuery = ''});

  @override
  Widget build(BuildContext context) {
    final noticias = FirebaseFirestore.instance
        .collection('noticias')
        .orderBy('fecha', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: noticias.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        final filtradas = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final cat = removeDiacritics((data['categoria'] ?? '').toString().toUpperCase());
          final matchesCategoria = categoria == null || cat == removeDiacritics(categoria!.toUpperCase());
          final matchesSearch = searchQuery.isEmpty ||
              data['contenido']?.toString().toLowerCase().contains(searchQuery.toLowerCase()) == true;
          return matchesCategoria && matchesSearch;
        }).toList();

        return _buildListaNoticias(filtradas);
      },
    );
  }
}

class NoticiasDestacadasScreen extends StatelessWidget {
  final String searchQuery;
  const NoticiasDestacadasScreen({super.key, this.searchQuery = ''});

  @override
  Widget build(BuildContext context) {
    final noticias = FirebaseFirestore.instance
        .collection('noticias')
        .where('destacada', isEqualTo: true)
        .orderBy('fecha', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: noticias.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        final filtradas = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return searchQuery.isEmpty ||
              data['contenido']?.toString().toLowerCase().contains(searchQuery.toLowerCase()) == true;
        }).toList();

        return _buildListaNoticias(filtradas);
      },
    );
  }
}

Widget _buildListaNoticias(List<QueryDocumentSnapshot> docs) {
  return ListView(
    padding: const EdgeInsets.all(10),
    children: docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return Card(
        color: const Color(0xFF2D6A4F),
        elevation: 4,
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
                      errorBuilder: (context, error, stackTrace) => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Text('📶 Sin conexión para la imagen', style: TextStyle(color: Colors.white38)),
                        ),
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
                    color: Color(0xFFD8F3DC),
                  ),
                ),
              if ((data['link'] ?? '').toString().isNotEmpty)
                InkWell(
                  onTap: () async {
                    final url = Uri.parse(data['link']);
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: Text(
                    data['link'],
                    style: const TextStyle(fontSize: 13, color: Colors.lightBlueAccent),
                  ),
                ),
              if ((data['departamento'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '📍 ${data['departamento'].toString().toUpperCase()}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              if ((data['contenido'] ?? '').toString().isNotEmpty)
                Text(
                  data['contenido'],
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                ),
              if (data['fecha'] != null && data['fecha'] is Timestamp)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    (data['fecha'] as Timestamp).toDate().toLocal().toString(),
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ),
            ],
          ),
        ),
      );
    }).toList(),
  );
}