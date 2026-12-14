import 'package:flutter/services.dart';

/// 저장한 파일 하나.
class SavedCardFile {
  const SavedCardFile({
    required this.uri,
    required this.name,
    required this.bytes,
  });

  /// 안드로이드가 준 `content://` 주소. 공유 시트에 넘긴다.
  final String uri;
  final String name;
  final int bytes;

  bool get ok => uri.isNotEmpty;

  /// 화면에 보여줄 한 줄. 예: `홍길동-앞면.png · 45.8KB`
  String label(String sizeText) => '$name · $sizeText';
}

/// 파일 저장·공유 통로.
///
/// 실제 기기에서는 [PlatformCardFileSink]가 네이티브 채널로 저장하고 공유한다.
/// 테스트는 가짜 구현을 넣어 화면 동작만 본다.
abstract class CardFileSink {
  Future<SavedCardFile> save({
    required String name,
    required Uint8List bytes,
    required String mimeType,
  });

  /// 저장한 파일 주소들을 공유 시트로 넘긴다. 시트를 열었으면 true.
  Future<bool> share({
    required List<String> uris,
    required String mimeType,
    required String subject,
  });
}

/// 안드로이드 네이티브(`app.dualcard/files`)로 저장·공유한다.
///
/// 저장 위치는 사진/다운로드(MediaStore Downloads)다. 저장한 주소는
/// `content://`라서 공유 시트에 그대로 넘길 수 있다(FileProvider 불필요).
class PlatformCardFileSink implements CardFileSink {
  const PlatformCardFileSink();

  static const MethodChannel channel = MethodChannel('app.dualcard/files');

  @override
  Future<SavedCardFile> save({
    required String name,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final String? uri = await channel.invokeMethod<String>('save', <String, Object>{
      'name': name,
      'bytes': bytes,
      'mimeType': mimeType,
    });
    if (uri == null || uri.isEmpty) {
      throw PlatformException(
        code: 'save_failed',
        message: '파일을 저장하지 못했습니다.',
      );
    }
    return SavedCardFile(uri: uri, name: name, bytes: bytes.length);
  }

  @override
  Future<bool> share({
    required List<String> uris,
    required String mimeType,
    required String subject,
  }) async {
    if (uris.isEmpty) return false;
    final bool? opened = await channel.invokeMethod<bool>('share', <String, Object>{
      'uris': uris,
      'mimeType': mimeType,
      'subject': subject,
    });
    return opened ?? false;
  }
}
