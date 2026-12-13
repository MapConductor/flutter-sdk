import 'dart:typed_data';

/// A failed request: a status other than the expected one, or a body that
/// does not fit.
class FetchException implements Exception {
  const FetchException(this.message);
  final String message;
  @override
  String toString() => 'FetchException: $message';
}

/// A finished HTTP response.
class FetchResult {
  const FetchResult(this.status, this.body, this._headers);
  final int status;
  final Uint8List body;
  final Map<String, String> _headers;

  /// A response header (lower-case name), or null when absent or, on the
  /// web, not exposed by the server's CORS headers.
  String? header(String name) => _headers[name.toLowerCase()];
}

/// What a [LocalEndpoint] answers for one request.
class EndpointReply {
  const EndpointReply(this.status, [this.body, this.contentType]);
  final int status;
  final Uint8List? body;
  final String? contentType;
}

/// Answers a request for the path below [LocalEndpoint.baseUrl].
typedef EndpointHandler = Future<EndpointReply> Function(List<String> path);
