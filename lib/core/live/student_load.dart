import 'dart:typed_data';

const studentLoadMaxBytes = 5 * 1024 * 1024;
const studentLoadChunkSize = 900000;
const studentLoadMaxChunks = 8;
const studentLoadExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

String? validateStudentLoad(String name, Uint8List bytes) {
  final extension = name.split('.').last.toLowerCase();
  if (!studentLoadExtensions.contains(extension)) {
    return 'Unsupported file type. Use PDF, JPG, JPEG, or PNG.';
  }
  if (name.length > 200 || name.contains('/') || name.contains(r'\')) {
    return 'Choose a file with a name of at most 200 characters.';
  }
  if (bytes.isEmpty || bytes.length > studentLoadMaxBytes) {
    return 'Choose a non-empty file no larger than 5 MB.';
  }
  final png =
      bytes.length >= 8 &&
      [
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
      ].asMap().entries.every((e) => bytes[e.key] == e.value);
  final jpg =
      bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
  final pdf =
      bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2d;
  if ((extension == 'png' && !png) ||
      ((extension == 'jpg' || extension == 'jpeg') && !jpg) ||
      (extension == 'pdf' && !pdf)) {
    return 'The file contents do not match its format. Choose a valid document.';
  }
  return null;
}
