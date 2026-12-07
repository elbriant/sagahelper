import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/account/account_routes.dart';
import 'package:sagahelper/core/stories/story_routes.dart';

void main() {
  test('story routes encode ids that contain path separators', () {
    expect(kStoriesRoute, '/extra/stories');
    expect(
      storyGroupRoute('group/a b'),
      '/extra/stories/group/group%2Fa%20b',
    );
    expect(
      storyFolderRoute('folder/a b'),
      '/extra/stories/other?folder=folder%2Fa+b',
    );
    expect(
      storyReaderRoute('part/a b'),
      '/extra/stories/read?part=part%2Fa+b',
    );
  });

  test('account routes encode the operator id', () {
    expect(kAccountRosterRoute, '/account/operators');
    expect(kAccountInventoryRoute, '/account/inventory');
    expect(kAccountPlayersRoute, '/account/players');
    expect(accountOperatorRoute('char_1'), '/account/operators/char_1');
    expect(
      accountOperatorRoute('char/a b'),
      '/account/operators/char%2Fa%20b',
    );
  });
}
