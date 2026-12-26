import 'package:kaammitra_mobile/core/firebase/backend_client.dart';

/// Sending the same words again after a lost connection keeps the request ID,
/// so nothing arrives twice. Other words get a new one.
class RequestIds {
  String? _content;
  String _id = '';

  String forContent(String content) {
    if (_content != content) {
      _content = content;
      _id = newRequestId();
    }
    return _id;
  }
}
