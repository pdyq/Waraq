import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/audio_resume.dart';
import 'package:waraq/data/database.dart';

void main() {
  test('persists, updates and clears the audio resume point', () {
    final db = WaraqDb.inMemory();
    final repository = AudioResumeRepository(db);
    expect(repository.load(), isNull);

    repository.save(7, 2, 12345, ayah: 67);
    final saved = repository.load()!;
    expect(saved.reciter, 7);
    expect(saved.chapter, 2);
    expect(saved.positionMs, 12345);
    expect(saved.ayah, 67);

    repository.save(5, 18, 900, ayah: 4);
    final updated = repository.load()!;
    expect(updated.reciter, 5);
    expect(updated.chapter, 18);
    expect(updated.ayah, 4);

    repository.clear();
    expect(repository.load(), isNull);
    db.close();
  });
}
