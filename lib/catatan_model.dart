import 'package:latlong2/latlong.dart';

enum NoteType { toko, rumah, kantor, lainnya }

class CatatanModel {
  final LatLng position;
  final String note;
  final String address;
  final NoteType type;

  CatatanModel({
    required this.position,
    required this.note,
    required this.address,
    this.type = NoteType.lainnya,
  });
}