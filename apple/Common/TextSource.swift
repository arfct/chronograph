import Foundation

/// Rows for the Text widget, read from a web address. The format is in
/// docs/text-widget.md. The address can hold a private token, so it never goes
/// to the log.
struct TextSource {
  struct Item: Codable, Equatable {
    var text: String
    var heading = false
    var start: Date?
    var end: Date?
    var url: URL?
  }

  struct Content: Codable, Equatable {
    var items: [Item]
    var fetched: Date
  }

  enum Failure: Error {
    case address, response, webPage, tooLarge

    var message: String {
      switch self {
      case .address: return "Enter an https address for this text"
      case .response: return "Unable to load text"
      case .webPage: return "The address returns a web page, not text"
      case .tooLarge: return "The text is larger than 64 KB"
      }
    }
  }

  static let maximumBytes = 64 * 1024
  static let maximumItems = 200

  /// `https` only; a missing scheme is filled in.
  static func url(from address: String) -> URL? {
    let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !address.isEmpty else { return nil }
    let full = address.contains("://") ? address : "https://" + address
    guard let url = URL(string: full), url.scheme?.lowercased() == "https",
          let host = url.host(), !host.isEmpty else { return nil }
    return url
  }

  // MARK: Loading

  /// The rows at `address`. When it can't be reached, the last rows it
  /// returned.
  static func load(_ address: String) async -> Result<Content, Failure> {
    guard let url = url(from: address) else { return .failure(.address) }
    let saved = savedContent()[url.absoluteString]
    // The app's previews and every placed widget rebuild together when a
    // setting changes; one request serves them.
    if let saved, abs(saved.fetched.timeIntervalSinceNow) < 30 { return .success(saved) }
    do {
      let content = Content(items: try await fetch(url), fetched: Date())
      store(content, for: url)
      return .success(content)
    } catch {
      if let saved { return .success(saved) }
      return .failure(error as? Failure ?? .response)
    }
  }

  private static func fetch(_ url: URL) async throws -> [Item] {
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
    request.setValue("application/json, text/plain;q=0.9, */*;q=0.1", forHTTPHeaderField: "Accept")
    let session = URLSession(configuration: .ephemeral)
    defer { session.finishTasksAndInvalidate() }

    let (bytes, response) = try await session.bytes(for: request)
    guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw Failure.response }
    if http.mimeType == "text/html" { throw Failure.webPage }
    // Read with a limit: a widget extension is killed for using much memory.
    var data = Data()
    for try await byte in bytes {
      data.append(byte)
      if data.count > maximumBytes { throw Failure.tooLarge }
    }
    return parse(data)
  }

  // MARK: Last good rows, one entry per address

  /// A file rather than the settings suite: the previews reload on every
  /// change to the suite, so saving there would load again without end.
  private static let savedFile = FileManager.default
    .containerURL(forSecurityApplicationGroupIdentifier: Keys.suiteName)?
    .appending(path: "Library/Caches/text-source.json")

  private static func store(_ content: Content, for url: URL) {
    guard let savedFile else { return }
    var all = savedContent()
    all[url.absoluteString] = content
    // Addresses that are no longer used fall out.
    let kept = all.sorted { $0.value.fetched > $1.value.fetched }.prefix(8)
    try? FileManager.default.createDirectory(at: savedFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? JSONEncoder().encode(Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) }))
      .write(to: savedFile, options: .atomic)
  }

  private static func savedContent() -> [String: Content] {
    savedFile.flatMap { try? Data(contentsOf: $0) }
      .flatMap { try? JSONDecoder().decode([String: Content].self, from: $0) } ?? [:]
  }

  // MARK: Parsing

  /// JSON when the body is JSON of the documented shape, otherwise text with
  /// one row per line.
  static func parse(_ data: Data) -> [Item] {
    let items = parseJSON(data) ?? parseText(String(decoding: data, as: UTF8.self))
    return Array(items.prefix(maximumItems))
  }

  static func parseText(_ text: String) -> [Item] {
    text.split(whereSeparator: \.isNewline).compactMap { line in
      let line = line.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("# ") {
        return Item(text: line.dropFirst(2).trimmingCharacters(in: .whitespaces), heading: true)
      }
      return line.isEmpty ? nil : Item(text: line)
    }
  }

  private struct Payload: Decodable {
    struct Row: Decodable {
      var text: String?
      var heading: String?
      var start: String?
      var end: String?
      var url: String?

      init(from decoder: Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) {
          self.text = text
          return
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        text = try values.decodeIfPresent(String.self, forKey: .text)
        heading = try values.decodeIfPresent(String.self, forKey: .heading)
        start = try values.decodeIfPresent(String.self, forKey: .start)
        end = try values.decodeIfPresent(String.self, forKey: .end)
        url = try values.decodeIfPresent(String.self, forKey: .url)
      }

      enum CodingKeys: CodingKey { case text, heading, start, end, url }
    }
    var items: [Row]
  }

  private static func parseJSON(_ data: Data) -> [Item]? {
    let decoder = JSONDecoder()
    guard let rows = (try? decoder.decode(Payload.self, from: data))?.items
            ?? (try? decoder.decode([Payload.Row].self, from: data)) else { return nil }
    return rows.compactMap { row in
      if let heading = row.heading, !heading.isEmpty { return Item(text: heading, heading: true) }
      guard let text = row.text, !text.isEmpty else { return nil }
      return Item(text: text, start: date(row.start), end: date(row.end), url: row.url.flatMap(URL.init(string:)))
    }
  }

  private static func date(_ string: String?) -> Date? {
    guard let string else { return nil }
    return (try? Date(string, strategy: .iso8601))
      ?? (try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
  }
}
