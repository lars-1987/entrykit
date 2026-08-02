import 'dart:math';
import 'dart:typed_data';

/// Identifier generation.
///
/// Hand-rolled rather than pulling in `uuid`, because entry_core depends on
/// nothing (ADR-003) and this is forty lines. The time-ordered property of v7
/// is load-bearing for the outbox, so it is worth being explicit about it.

final Random _secureRandom = Random.secure();

/// A UUIDv7: 48 bits of Unix milliseconds, then randomness.
///
/// Used for primary keys. Chosen over v4 because v7 sorts lexicographically in
/// creation order, which keeps b-tree index locality sane when these rows reach
/// Postgres (ADR-004 phase two) and makes the outbox naturally FIFO.
String uuidV7({DateTime? at, Random? random}) {
  final rng = random ?? _secureRandom;
  final ms = (at ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
  final bytes = Uint8List(16);

  // 48-bit big-endian timestamp.
  bytes[0] = (ms >> 40) & 0xFF;
  bytes[1] = (ms >> 32) & 0xFF;
  bytes[2] = (ms >> 24) & 0xFF;
  bytes[3] = (ms >> 16) & 0xFF;
  bytes[4] = (ms >> 8) & 0xFF;
  bytes[5] = ms & 0xFF;

  for (var i = 6; i < 16; i++) {
    bytes[i] = rng.nextInt(256);
  }

  bytes[6] = 0x70 | (bytes[6] & 0x0F); // version 7
  bytes[8] = 0x80 | (bytes[8] & 0x3F); // RFC 4122 variant

  return _format(bytes);
}

/// A UUIDv4: randomness only.
///
/// Used for idempotency keys. Deliberately *not* v7 — an idempotency key
/// should carry no information and imply no ordering. See ADR-004.
String uuidV4({Random? random}) {
  final rng = random ?? _secureRandom;
  final bytes = Uint8List(16);
  for (var i = 0; i < 16; i++) {
    bytes[i] = rng.nextInt(256);
  }
  bytes[6] = 0x40 | (bytes[6] & 0x0F); // version 4
  bytes[8] = 0x80 | (bytes[8] & 0x3F); // RFC 4122 variant
  return _format(bytes);
}

String _format(Uint8List b) {
  final hex = StringBuffer();
  for (final byte in b) {
    hex.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  final s = hex.toString();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}'
      '-${s.substring(16, 20)}-${s.substring(20)}';
}
