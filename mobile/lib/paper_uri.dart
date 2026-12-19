/// Direct educational documents only. Never forward app credentials or a
/// caller-supplied redirect URL to a browser.
bool isPaperUri(Uri uri) {
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasQuery ||
      !const {
        'dpfc-ci.net',
        'ecole-ci.org',
        'fomesoutra.com',
        'www.fomesoutra.com'
      }.contains(uri.host)) return false;
  if (uri.hasFragment &&
      !RegExp(r'^page=[1-9][0-9]*$').hasMatch(uri.fragment)) {
    return false;
  }
  final path = uri.path.toLowerCase();
  return path.endsWith('.pdf') ||
      path.endsWith('.doc') ||
      path.endsWith('.docx') ||
      path.endsWith('/file');
}
