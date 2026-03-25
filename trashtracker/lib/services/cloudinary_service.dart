import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class CloudinaryService {
  static const cloudName = "dh1ls0psw";
  static const uploadPreset = "trash_tracker_upload";

  static Future<Map<String, dynamic>?> uploadImage(Uint8List bytes) async {
    final uri = Uri.parse(
      "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
    );

    final request = http.MultipartRequest("POST", uri);

    request.fields["upload_preset"] = uploadPreset;

    request.files.add(
      http.MultipartFile.fromBytes("file", bytes, filename: "complaint.jpg"),
    );

    final response = await request.send();
    final res = await http.Response.fromStream(response);

    if (response.statusCode == 200) {
      return jsonDecode(res.body);
    }

    return null;
  }
}
