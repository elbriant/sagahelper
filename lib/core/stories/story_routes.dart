const String kStoriesRoute = '/extra/stories';

/// Los ids extra de `story_table` contienen `/`; la query evita que go_router
/// los trate como segmentos de ruta.
String storyReaderRoute(String partId) {
  return '$kStoriesRoute/read?part=${Uri.encodeQueryComponent(partId)}';
}

String storyGroupRoute(String groupId) {
  return '$kStoriesRoute/group/${Uri.encodeComponent(groupId)}';
}

String storyFolderRoute(String folderKey) {
  return '$kStoriesRoute/other?folder=${Uri.encodeQueryComponent(folderKey)}';
}
