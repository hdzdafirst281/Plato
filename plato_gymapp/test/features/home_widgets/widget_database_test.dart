import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:plato_gymapp/core/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory folder;
  late String path;
  setUpAll(() {
    sql.databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('plato-widget-db-test-');
    await sql.databaseFactory.setDatabasesPath(folder.path);
    path = '${folder.path}/plato_app_database.db';
  });
  tearDown(() async {
    final root = Directory.systemTemp.absolute.path;
    expect(folder.absolute.path.startsWith(root), isTrue);
    expect(
      folder.path.split(Platform.pathSeparator).last,
      startsWith('plato-widget-db-test-'),
    );
    await folder.delete(recursive: true);
  });

  test(
    'Missing DB stays missing instead of creating an empty app database',
    () async {
      await expectLater(
        AppDatabase.openWidgetReadOnlyConnection(),
        throwsStateError,
      );
      expect(await File(path).exists(), isFalse);
    },
  );

  test(
    'Old schema is rejected without upgrading or touching its bytes',
    () async {
      final original = await sql.openDatabase(path);
      await original.setVersion(7);
      await original.close();
      final before = await File(path).readAsBytes();
      await expectLater(
        AppDatabase.openWidgetReadOnlyConnection(),
        throwsStateError,
      );
      expect(await File(path).readAsBytes(), before);
    },
  );

  test(
    'Supported schema is genuinely read-only, including SQL writes',
    () async {
      final original = await sql.openDatabase(path);
      await original.setVersion(8);
      await original.close();
      final before = await File(path).readAsBytes();
      final connection = await AppDatabase.openWidgetReadOnlyConnection();
      try {
        expect(await connection.database.rawQuery('SELECT 1 AS value'), [
          {'value': 1},
        ]);
        await expectLater(
          connection.database.execute(
            'CREATE TABLE forbidden_write (id INTEGER)',
          ),
          throwsA(isA<sql.DatabaseException>()),
        );
      } finally {
        await connection.close();
      }
      expect(await File(path).readAsBytes(), before);
    },
  );
}
