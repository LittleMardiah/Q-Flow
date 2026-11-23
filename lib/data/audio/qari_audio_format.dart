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
