// Import paket yang dibutuhkan
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlong;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catatan_model.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const MapScreen()
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<CatatanModel> _savedNotes = [];
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  // Fungsi untuk mendapatkan lokasi saat ini
  Future<void> _findMyLocation() async {
    // Cek layanan dan izin GPS
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    // Ambil posisi
    Position position = await Geolocator.getCurrentPosition();

    // Pindahkan kamera peta
    _mapController.move(
      latlong.LatLng(position.latitude, position.longitude),
      15.0
    );
  }

  // Fungsi menangani Long Press pada peta
  void _handleLongPress(TapPosition _, latlong.LatLng point) async {
    // Reverse Geocoding (Koordinat -> Alamat)
    List<Placemark> placemarks = await placemarkFromCoordinates(
      point.latitude, point.longitude
    );
    String address = placemarks.first.street ?? "Alamat tidak dikenal";

    // Tampilkan Dialog untuk input catatan dan jenis
    var result = await _showNoteDialog();
    if (result != null) {
      setState(() {
        _savedNotes.add(CatatanModel(
          position: point,
          note: result['note'],
          address: address,
          type: result['type']
        ));
      });
      _saveNotes(); // Simpan ke SharedPreferences
    }
  }

  // Fungsi untuk menampilkan dialog input catatan
  Future<Map<String, dynamic>?> _showNoteDialog() async {
    String? inputNote;
    NoteType selectedType = NoteType.lainnya;

    return await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Tambah Catatan"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                onChanged: (value) {
                  inputNote = value;
                },
                decoration: const InputDecoration(
                  hintText: "Masukkan catatan Anda",
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<NoteType>(
                value: selectedType,
                decoration: const InputDecoration(
                  labelText: "Jenis Catatan",
                ),
                items: NoteType.values.map((NoteType type) {
                  return DropdownMenuItem<NoteType>(
                    value: type,
                    child: Text(_getNoteTypeString(type)),
                  );
                }).toList(),
                onChanged: (NoteType? newValue) {
                  if (newValue != null) {
                    selectedType = newValue;
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Batal
              },
              child: const Text("Batal"),
            ),
            TextButton(
              onPressed: () {
                if (inputNote != null && inputNote!.isNotEmpty) {
                  Navigator.of(context).pop({
                    'note': inputNote,
                    'type': selectedType
                  }); // Simpan
                }
              },
              child: const Text("Simpan"),
            ),
          ],
        );
      }
    );
  }

  // Fungsi untuk mendapatkan string dari NoteType
  String _getNoteTypeString(NoteType type) {
    switch (type) {
      case NoteType.toko:
        return "Toko";
      case NoteType.rumah:
        return "Rumah";
      case NoteType.kantor:
        return "Kantor";
      case NoteType.lainnya:
        return "Lainnya";
    }
  }

  // Fungsi untuk mendapatkan ikon berdasarkan jenis catatan
  IconData _getIconForType(NoteType type) {
    switch (type) {
      case NoteType.toko:
        return Icons.store;
      case NoteType.rumah:
        return Icons.home;
      case NoteType.kantor:
        return Icons.work;
      case NoteType.lainnya:
        return Icons.place;
    }
  }

  // Fungsi untuk mendapatkan warna berdasarkan jenis catatan
  Color _getColorForType(NoteType type) {
    switch (type) {
      case NoteType.toko:
        return Colors.blue;
      case NoteType.rumah:
        return Colors.green;
      case NoteType.kantor:
        return Colors.orange;
      case NoteType.lainnya:
        return Colors.red;
    }
  }

  // Fungsi untuk menampilkan detail catatan
  void _showNoteDetails(CatatanModel note) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(_getNoteTypeString(note.type)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Catatan: ${note.note}", style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text("Alamat: ${note.address}"),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text("Tutup"),
            ),
            TextButton(
              onPressed: () {
                _deleteNote(note);
                Navigator.of(context).pop();
              },
              child: const Text("Hapus"),
            ),
          ],
        );
      },
    );
  }

  // Fungsi untuk menghapus catatan
  void _deleteNote(CatatanModel note) {
    setState(() {
      _savedNotes.remove(note);
      _saveNotes();
    });
  }

  // Fungsi untuk menyimpan catatan ke SharedPreferences
  Future<void> _saveNotes() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> notesJson = _savedNotes.map((note) =>
      '${note.position.latitude},${note.position.longitude}|${note.note}|${note.address}|${_noteTypeToString(note.type)}'
    ).toList();
    await prefs.setStringList('saved_notes', notesJson);
  }

  // Fungsi untuk memuat catatan dari SharedPreferences
  Future<void> _loadNotes() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? notesJson = prefs.getStringList('saved_notes');

    if (notesJson != null) {
      _savedNotes = notesJson.map((noteString) {
        List<String> parts = noteString.split('|');
        if (parts.length >= 4) {
          List<String> latLngParts = parts[0].split(',');
          double lat = double.tryParse(latLngParts[0]) ?? 0;
          double lng = double.tryParse(latLngParts[1]) ?? 0;
          String note = parts[1];
          String address = parts[2];
          NoteType type = _stringToNoteType(parts[3]);

          return CatatanModel(
            position: latlong.LatLng(lat, lng),
            note: note,
            address: address,
            type: type,
          );
        }
        return CatatanModel(
          position: const latlong.LatLng(0, 0),
          note: 'Error loading note',
          address: 'Error loading address',
          type: NoteType.lainnya,
        );
      }).toList();
      setState(() {});
    }
  }

  // Fungsi pembantu untuk konversi NoteType ke string
  String _noteTypeToString(NoteType type) {
    switch (type) {
      case NoteType.toko:
        return 'toko';
      case NoteType.rumah:
        return 'rumah';
      case NoteType.kantor:
        return 'kantor';
      case NoteType.lainnya:
        return 'lainnya';
    }
  }

  // Fungsi pembantu untuk konversi string ke NoteType
  NoteType _stringToNoteType(String typeString) {
    switch (typeString) {
      case 'toko':
        return NoteType.toko;
      case 'rumah':
        return NoteType.rumah;
      case 'kantor':
        return NoteType.kantor;
      case 'lainnya':
        return NoteType.lainnya;
      default:
        return NoteType.lainnya;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Geo-Catatan")),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: const latlong.LatLng(-6.2, 106.8),
          initialZoom: 13.0,
          onLongPress: _handleLongPress,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          ),
          MarkerLayer(
            markers: _savedNotes.map((n) => Marker(
              point: n.position,
              child: IconButton(
                icon: Icon(
                  _getIconForType(n.type),
                  color: _getColorForType(n.type),
                  size: 30,
                ),
                onPressed: () {
                  _showNoteDetails(n);
                },
              ),
            )).toList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _findMyLocation,
        child: const Icon(Icons.my_location),
      ),
    );
  }
}
