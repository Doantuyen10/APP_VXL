class FilenameNormalizer {
  const FilenameNormalizer._();

  static const String _vietnameseChars =
      'àáạảãâầấậẩẫăằắặẳẵ'
      'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ'
      'èéẹẻẽêềếệểễ'
      'ÈÉẸẺẼÊỀẾỆỂỄ'
      'ìíịỉĩ'
      'ÌÍỊỈĨ'
      'òóọỏõôồốộổỗơờớợởỡ'
      'ÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ'
      'ùúụủũưừứựửữ'
      'ÙÚỤỦŨƯỪỨỰỬỮ'
      'ỳýỵỷỹ'
      'ỲÝỴỶỸ'
      'đĐ';

  static const String _asciiReplacements =
      'aaaaaaaaaaaaaaaaa'
      'AAAAAAAAAAAAAAAAA'
      'eeeeeeeeeee'
      'EEEEEEEEEEE'
      'iiiii'
      'IIIII'
      'ooooooooooooooooo'
      'OOOOOOOOOOOOOOOOO'
      'uuuuuuuuuuu'
      'UUUUUUUUUUU'
      'yyyyy'
      'YYYYY'
      'dD';

  static String stripVietnameseDiacritics(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      final idx = _vietnameseChars.indexOf(ch);
      buffer.write(idx >= 0 ? _asciiReplacements[idx] : ch);
    }
    return buffer.toString();
  }

  /// Normalizes filenames for FAT32 SD card and ST7789 ASCII font display
  /// (per Section 7.3 of the project specification).
  static String normalizeForSd(
    String rawName, {
    String defaultExtension = '.mp3',
    int maxLength = 60,
  }) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'track$defaultExtension';
    }

    String ext = defaultExtension;
    String base = trimmed;

    final dotIndex = trimmed.lastIndexOf('.');
    if (dotIndex > 0 && dotIndex < trimmed.length - 1) {
      final candidateExt = trimmed.substring(dotIndex).toLowerCase();
      if (candidateExt == '.mp3' || candidateExt == '.wav') {
        ext = candidateExt;
        base = trimmed.substring(0, dotIndex);
      }
    }

    var ascii = stripVietnameseDiacritics(base);
    ascii = ascii.replaceAll(RegExp(r'[^A-Za-z0-9\-_]+'), '_');
    ascii = ascii.replaceAll(RegExp(r'_+'), '_');
    ascii = ascii.replaceAll(RegExp(r'^_+|_+$'), '');

    if (ascii.isEmpty) {
      ascii = 'audio_track';
    }

    final maxBaseLen = (maxLength - ext.length).clamp(8, 56);
    if (ascii.length > maxBaseLen) {
      ascii = ascii.substring(0, maxBaseLen);
      ascii = ascii.replaceAll(RegExp(r'_+$'), '');
    }

    return '$ascii$ext';
  }

  static bool isSupportedAudioExtension(String fileName) {
    final lower = fileName.toLowerCase().trim();
    return lower.endsWith('.mp3') || lower.endsWith('.wav');
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024.0;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024.0;
    return '${mb.toStringAsFixed(2)} MB';
  }
}
