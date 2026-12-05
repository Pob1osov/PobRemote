/// Tiny helpers for the flat XML documents GameStream servers return.
///
/// The responses look like `<root status_code="200"><paired>1</paired></root>`
/// and never nest the values we read, so a full XML parser is unnecessary.
library;

class GfXml {
  GfXml._();

  /// Return the text content of the first `<tagName>` element, or null.
  static String? tag(String xml, String tagName) {
    final open = '<' + tagName;
    final start = xml.indexOf(open);
    if (start < 0) {
      return null;
    }
    final gt = xml.indexOf('>', start);
    if (gt < 0) {
      return null;
    }
    if (xml[gt - 1] == '/') {
      // Self closing element, no content.
      return '';
    }
    final close = '</' + tagName + '>';
    final end = xml.indexOf(close, gt);
    if (end < 0) {
      return null;
    }
    return xml.substring(gt + 1, end).trim();
  }

  /// Return an attribute value from the opening `<root ...>` element.
  static String? rootAttribute(String xml, String attribute) {
    final start = xml.indexOf('<root');
    if (start < 0) {
      return null;
    }
    final gt = xml.indexOf('>', start);
    if (gt < 0) {
      return null;
    }
    final header = xml.substring(start, gt);
    final pattern = RegExp(attribute + r'\s*=\s*"([^"]*)"');
    final match = pattern.firstMatch(header);
    return match?.group(1);
  }

  /// Status code reported by the server, 200 when absent.
  static int statusCode(String xml) {
    final raw = rootAttribute(xml, 'status_code');
    if (raw == null) {
      return 200;
    }
    return int.tryParse(raw) ?? 200;
  }

  /// Human readable failure message, if the server sent one.
  static String? statusMessage(String xml) => rootAttribute(xml, 'status_message');
}
