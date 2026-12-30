import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class VaultException implements Exception {
  VaultException(this.message);
  final String message;
  @override
  String toString() => 'VaultException: $message';
}

/// Encrypts downloaded PDFs with AES-256-GCM, in chunks, using a key kept in the
/// Android keystore. Files on disk cannot be opened outside this app.
///
/// Layout: "DSE1" | chunkSize (4 bytes) | records...
/// Each record: nonce (12) | ciphertext | MAC (16).
/// The chunk number and a "last chunk" flag are bound in as associated data,
/// so chunks cannot be reordered, dropped or cut off without detection.
class FileVault {
  FileVault(List<int> key, {this.chunkSize = 1024 * 1024})
    : _key = SecretKey(key),
      assert(key.length == 32);

  static const _magic = [0x44, 0x53, 0x45, 0x31]; // DSE1
  final SecretKey _key;
  final int chunkSize;
  final _aes = AesGcm.with256bits();

  List<int> _aad(int index, bool last) {
    final b = ByteData(5)
      ..setUint32(0, index)
      ..setUint8(4, last ? 1 : 0);
    return b.buffer.asUint8List();
  }

  /// Writes to a temporary file first and renames it at the end, so a crash or a
  /// full disk never leaves a half-written file that looks finished.
  Future<void> encryptFile(File source, File target) async {
    final tmp = File('${target.path}.tmp');
    final raf = await source.open();
    RandomAccessFile? out;
    var ok = false;
    try {
      out = await tmp.open(mode: FileMode.write);
      final total = await raf.length();
      await out.writeFrom(_magic);
      await out.writeFrom(
        (ByteData(4)..setUint32(0, chunkSize)).buffer.asUint8List(),
      );
      var index = 0;
      var done = 0;
      do {
        final chunk = await raf.read(chunkSize);
        done += chunk.length;
        final last = done >= total;
        final box = await _aes.encrypt(
          chunk,
          secretKey: _key,
          aad: _aad(index, last),
        );
        await out.writeFrom(box.nonce);
        await out.writeFrom(box.cipherText);
        await out.writeFrom(box.mac.bytes);
        index++;
      } while (done < total);
      await out.flush();
      ok = true;
    } finally {
      await out?.close();
      await raf.close();
      if (ok) {
        await tmp.rename(target.path);
      } else if (await tmp.exists()) {
        await tmp.delete();
      }
    }
  }

  /// Decrypts into memory only (never back to disk). Reads one chunk at a time.
  Future<Uint8List> decryptFile(File file) async {
    final raf = await file.open();
    try {
      final length = await raf.length();
      final head = await raf.read(8);
      if (head.length < 8 || !_hasMagic(head)) {
        throw VaultException('not a vault file');
      }
      final size = ByteData.sublistView(head, 4, 8).getUint32(0);
      final out = BytesBuilder(copy: false);
      var pos = 8;
      var index = 0;
      while (pos < length) {
        final full = 12 + size + 16;
        final recLen = length - pos >= full ? full : length - pos;
        if (recLen < 28) throw VaultException('cut off');
        final last = pos + recLen >= length;
        final rec = await raf.read(recLen);
        final box = SecretBox(
          rec.sublist(12, recLen - 16),
          nonce: rec.sublist(0, 12),
          mac: Mac(rec.sublist(recLen - 16)),
        );
        try {
          out.add(
            await _aes.decrypt(box, secretKey: _key, aad: _aad(index, last)),
          );
        } on SecretBoxAuthenticationError {
          throw VaultException('damaged or wrong key');
        }
        pos += recLen;
        index++;
      }
      if (index == 0) throw VaultException('empty');
      return out.takeBytes();
    } finally {
      await raf.close();
    }
  }

  bool _hasMagic(List<int> b) =>
      b[0] == _magic[0] &&
      b[1] == _magic[1] &&
      b[2] == _magic[2] &&
      b[3] == _magic[3];
}
