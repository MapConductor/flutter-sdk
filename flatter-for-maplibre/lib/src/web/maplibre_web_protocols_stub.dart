/// Nothing to register off the web: local tiles are served over loopback HTTP
/// and raster headers go through the native HTTP client.
void ensureMapLibreWebProtocols() {}

/// The URL as given: native platforms add headers in their HTTP client.
String mapLibreWebRasterUrl(String url) => url;
