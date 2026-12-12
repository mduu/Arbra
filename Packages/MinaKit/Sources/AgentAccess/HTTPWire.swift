import Foundation
import MCP

/// The few bits of HTTP/1.1 the loopback MCP endpoint needs: one request per connection, bodies with `Content-Length`.
enum HTTPWire {
    static let maxHeadSize = 64 * 1024
    static let maxBodySize = 8 * 1024 * 1024

    enum ParseResult {
        /// More bytes are needed.
        case incomplete
        case request(HTTPRequest)
        /// The bytes are no request we serve; answer with this status and close.
        case invalid(status: Int)
    }

    /// Parses a request from the bytes received so far.
    static func parse(_ data: Data) -> ParseResult {
        guard let headEnd = data.range(of: Data("\r\n\r\n".utf8)) else {
            return data.count > maxHeadSize ? .invalid(status: 431) : .incomplete
        }
        let head = String(decoding: data[data.startIndex..<headEnd.lowerBound], as: UTF8.self)
        var lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count == 3 else { return .invalid(status: 400) }
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { return .invalid(status: 400) }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces)
            headers[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let request = HTTPRequest(method: String(requestLine[0]), headers: headers, path: String(requestLine[1]))
        if request.header("Transfer-Encoding") != nil { return .invalid(status: 411) }
        let length = request.header("Content-Length").flatMap(Int.init) ?? 0
        guard length >= 0, length <= maxBodySize else { return .invalid(status: 413) }
        let body = data[headEnd.upperBound...]
        guard body.count >= length else { return .incomplete }
        return .request(
            HTTPRequest(
                method: request.method, headers: headers, body: length > 0 ? Data(body.prefix(length)) : nil,
                path: request.path))
    }

    /// Serializes a response; the connection closes after it.
    static func serialize(status: Int, headers: [String: String], body: Data?) -> Data {
        var head = "HTTP/1.1 \(status) \(reason(status))\r\n"
        var headers = headers
        headers["Content-Length"] = String(body?.count ?? 0)
        headers["Connection"] = "close"
        for (name, value) in headers.sorted(by: { $0.key < $1.key }) { head += "\(name): \(value)\r\n" }
        head += "\r\n"
        return Data(head.utf8) + (body ?? Data())
    }

    static let reasons: [Int: String] = [
        200: "OK", 202: "Accepted", 400: "Bad Request", 401: "Unauthorized", 404: "Not Found",
        405: "Method Not Allowed", 406: "Not Acceptable", 411: "Length Required", 413: "Content Too Large",
        421: "Misdirected Request", 431: "Request Header Fields Too Large",
    ]

    static func reason(_ status: Int) -> String {
        reasons[status] ?? (status < 500 ? "Client Error" : "Server Error")
    }
}
