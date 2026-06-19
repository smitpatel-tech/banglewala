String formatNetworkError(Object? e) {
  if (e == null) return 'Unknown error';
  final msg = e.toString();
  if (msg.contains('SocketException') ||
      msg.contains('Failed host lookup') ||
      msg.contains('ClientException') ||
      msg.contains('Connection refused') ||
      msg.contains('Network is unreachable')) {
    return 'Please check your internet connection.';
  }
  return msg.isNotEmpty && msg != 'null' ? msg : 'Something went wrong. Please try again.';
}
