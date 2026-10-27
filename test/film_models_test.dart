import 'package:flutter_test/flutter_test.dart';
import 'package:film_vault/models/film_format.dart';
import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';

void main() {
  group('FilmFormat Tests', () {
    test('Presets contain standard 135 and 120 formats', () {
      expect(FilmFormat.presets.length, greaterThanOrEqualTo(5));
      final full135 = FilmFormat.findById('135_full');
      expect(full135.displayName, equals('135 全画幅'));
      expect(full135.aspectRatio, equals(1.5));
      expect(full135.defaultFrames, equals(36));

      final half135 = FilmFormat.findById('135_half');
      expect(half135.displayName, equals('135 半格'));
      expect(half135.defaultFrames, equals(72));

      final format120 = FilmFormat.findById('120_6x6');
      expect(format120.aspectRatio, equals(1.0));
      expect(format120.defaultFrames, equals(12));
    });

    test('findById flexibly normalizes legacy format names and strings', () {
      expect(FilmFormat.findById('135 全画幅（36 张）').id, equals('135_full'));
      expect(FilmFormat.findById('135 全画幅 (36张)').id, equals('135_full'));
      expect(FilmFormat.findById('135 全画幅').id, equals('135_full'));
      expect(FilmFormat.findById('135 半格（72 张）').id, equals('135_half'));
      expect(FilmFormat.findById('135 半格 (72张)').id, equals('135_half'));
      expect(FilmFormat.findById('135 半格').id, equals('135_half'));
    });
  });

  group('FilmRoll Domain Tests', () {
    test('FilmRoll serialization and deserialization retains all fields', () {
      final now = DateTime.now();
      final roll = FilmRoll(
        id: 'test-roll-1',
        filmStock: 'Kodak Portra 400',
        formatId: '135_full',
        startDate: now,
        endLocation: '京都·鸭川',
        cameraModel: 'Leica M6',
        notes: '推连冲 +1档，注意高光保护',
        status: RollStatus.shooting,
        createdAt: now,
        updatedAt: now,
        photos: [
          FilmPhoto(
            id: 'photo-1',
            rollId: 'test-roll-1',
            filePath: '/mock/path/frame_1.jpg',
            fileName: 'frame_1.jpg',
            frameNumber: 1,
            importedAt: now,
          ),
        ],
      );

      final json = roll.toJson();
      final deserialized = FilmRoll.fromJson(json);

      expect(deserialized.id, equals('test-roll-1'));
      expect(deserialized.filmStock, equals('Kodak Portra 400'));
      expect(deserialized.formatId, equals('135_full'));
      expect(deserialized.endLocation, equals('京都·鸭川'));
      expect(deserialized.cameraModel, equals('Leica M6'));
      expect(deserialized.notes, equals('推连冲 +1档，注意高光保护'));
      expect(deserialized.status, equals(RollStatus.shooting));
      expect(deserialized.photoCount, equals(1));
      expect(deserialized.photos.first.fileName, equals('frame_1.jpg'));
    });

    test('FilmRoll copyWith updates correctly', () {
      final now = DateTime.now();
      final roll = FilmRoll(
        id: 'test-roll-2',
        filmStock: 'Fuji C200',
        formatId: '135_full',
        startDate: now,
        endLocation: '上海',
        cameraModel: 'Olympus OM-1',
        createdAt: now,
        updatedAt: now,
      );

      final updated = roll.copyWith(
        endLocation: '上海·武康路',
        notes: '搭配 50mm f/1.4 拍摄',
      );

      expect(updated.endLocation, equals('上海·武康路'));
      expect(updated.notes, equals('搭配 50mm f/1.4 拍摄'));
      expect(updated.filmStock, equals('Fuji C200'));
    });
  });
}
