import 'dart:convert';
import 'dart:io';

const String storyFixturesPath = 'test/fixtures/story';

String readStoryFixture(String name) {
  return File('$storyFixturesPath/$name').readAsStringSync();
}

Map<String, dynamic> loadStoryFixture(String name) {
  return jsonDecode(readStoryFixture(name)) as Map<String, dynamic>;
}
