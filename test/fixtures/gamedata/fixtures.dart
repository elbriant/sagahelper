import 'dart:convert';
import 'dart:io';

const String gamedataFixturesPath = 'test/fixtures/gamedata';

String readGamedataFixture(String name) {
  return File('$gamedataFixturesPath/$name').readAsStringSync();
}

Map<String, dynamic> loadGamedataFixture(String name) {
  return jsonDecode(readGamedataFixture(name)) as Map<String, dynamic>;
}
