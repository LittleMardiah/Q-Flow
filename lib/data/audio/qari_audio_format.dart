/// Format audio Qari yang didukung bersama oleh validator aset, katalog
/// runtime, dan cache lokal. File ini sengaja tidak bergantung pada Flutter
/// agar dapat dijalankan oleh `tool/validate_qari_audio.dart`.
const Set<String> supportedQariAudioExtensions = <String>{
  '.aac',
  '.m4a',
  '.mp3',
  '.ogg',
  '.wav',
};

String qariAudioExtension(String path) {
  final int dot = path.lastIndexOf('.');
  if (dot < 0 || dot == path.length - 1) {
    return '';
  }
  return path.substring(dot).toLowerCase();
}

bool isSupportedQariAudioPath(String path) {
  return supportedQariAudioExtensions.contains(qariAudioExtension(path));
}

/// Pemeriksaan awal isi berkas sebelum aset audio dibundel. Ini bukan decoder
/// penuh; tujuannya menolak berkas kosong atau container yang jelas berbeda
/// dari ekstensinya agar kesalahan tertangkap saat validasi, bukan saat user
/// menekan tombol putar.
bool hasSupportedQariAudioSignature(String extension, List<int> header) {
  bool startsWithAscii(int offset, String text) {
    if (header.length < offset + text.length) {
      return false;
    }
    for (int i = 0; i < text.length; i++) {
      if (header[offset + i] != text.codeUnitAt(i)) {
        return false;
      }
    }
    return true;
  }

  switch (extension.toLowerCase()) {
    case '.wav':
      return header.length >= 12 &&
          startsWithAscii(0, 'RIFF') &&
          startsWithAscii(8, 'WAVE');
    case '.ogg':
      return startsWithAscii(0, 'OggS');
    case '.m4a':
      return startsWithAscii(4, 'ftyp');
    case '.mp3':
      if (startsWithAscii(0, 'ID3')) {
        return true;
      }
      return header.length >= 2 &&
          header[0] == 0xFF &&
          (header[1] & 0xE0) == 0xE0;
    case '.aac':
      return header.length >= 2 &&
          header[0] == 0xFF &&
          (header[1] & 0xF6) == 0xF0;
    default:
      return false;
  }
}
