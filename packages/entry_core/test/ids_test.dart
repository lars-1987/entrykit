import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';

void main() {
  final uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  group('uuidV7', () {
    test('is well-formed and carries version 7 and the RFC variant', () {
      final id = uuidV7();
      expect(id, matches(uuidPattern));
      expect(id[14], '7');
      expect('89ab'.contains(id[19]), isTrue, reason: 'variant nibble');
    });

    test('sorts lexicographically in creation order', () {
      // The reason for choosing v7 over v4: index locality in Postgres and a
      // naturally FIFO outbox. If this breaks, both of those quietly stop
      // being true.
      final ids = [
        uuidV7(at: DateTime.utc(2026, 1, 1)),
        uuidV7(at: DateTime.utc(2026, 6, 1)),
        uuidV7(at: DateTime.utc(2026, 8, 2)),
      ];

      expect([...ids]..sort(), ids);
    });

    test('is unique across a tight loop', () {
      final ids = {for (var i = 0; i < 2000; i++) uuidV7()};
      expect(ids, hasLength(2000));
    });
  });

  group('uuidV4', () {
    test('is well-formed and carries version 4', () {
      final key = uuidV4();
      expect(key, matches(uuidPattern));
      expect(key[14], '4');
      expect('89ab'.contains(key[19]), isTrue);
    });

    test('is unique across a tight loop', () {
      final keys = {for (var i = 0; i < 2000; i++) uuidV4()};
      expect(keys, hasLength(2000));
    });
  });
}
