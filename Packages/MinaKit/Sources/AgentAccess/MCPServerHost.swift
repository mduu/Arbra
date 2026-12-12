import Foundation
import MCP
import Network
import Synchronization
import os

/// The one MCP server of a process (`specs/architecture.md` §6): MCP streamable HTTP on 127.0.0.1, a bearer token per
/// session that decides its scope. Requests without a valid token get 401 and never reach the command table.
///
/// Each token gets its own SDK server behind a stateless HTTP transport (JSON responses, no SSE), so request IDs of
/// different sessions never mix and a client that initializes again simply gets a fresh server.
public actor MCPServerHost {
    private let table: CommandTable
    private let requestedPort: UInt16?
    private let queue = DispatchQueue(label: "mina.mcp.http")
    private let logger = Logger(subsystem: "com.marcduerst.mina", category: "mcp")
    private var listener: NWListener?
    private var endpoint: URL?
    private var scopes: [String: CommandScope] = [:]
    private var sessions: [String: Task<Session, Never>] = [:]

    private struct Session {
        let server: Server
        let transport: StatelessHTTPServerTransport
    }

    /// - Parameter port: a fixed port; `nil` picks a free one.
    public init(table: CommandTable, port: UInt16? = nil) {
        self.table = table
        self.requestedPort = port
    }

    /// Starts listening (once) and returns the endpoint, e.g. `http://127.0.0.1:52011/mcp`.
    public func start() async throws -> URL {
        if let endpoint { return endpoint }
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(
            host: .ipv4(.loopback), port: requestedPort.flatMap(NWEndpoint.Port.init) ?? .any)
        parameters.acceptLocalOnly = true
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            Task { await self?.serve(connection) }
        }
        let port = try await Self.waitUntilReady(listener, queue: queue)
        guard let url = URL(string: "http://127.0.0.1:\(port)/mcp") else { throw URLError(.badURL) }
        self.listener = listener
        self.endpoint = url
        logger.info("MCP server listening on port \(port, privacy: .public)")
        return url
    }

    /// Stops listening and ends all sessions; tokens stay registered for a later `start()`.
    public func stop() {
        listener?.cancel()
        listener = nil
        endpoint = nil
        let running = sessions.values
        sessions = [:]
        Task { for session in running { await session.value.server.stop() } }
    }

    /// Creates a token for a session with this scope.
    public func register(scope: CommandScope) -> String {
        var generator = SystemRandomNumberGenerator()
        let token = (0..<32).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &generator)) }
            .joined()
        scopes[token] = scope
        return token
    }

    /// Removes a token; its requests get 401 from now on.
    public func revoke(token: String) {
        scopes[token] = nil
        if let session = sessions.removeValue(forKey: token) {
            Task { await session.value.server.stop() }
        }
    }

    /// The JSON for Claude Code's `--mcp-config`.
    public static func claudeMCPConfig(url: URL, token: String) -> String {
        let config: JSONValue = .object([
            "mcpServers": .object([
                "mina": .object([
                    "type": .string("http"), "url": .string(url.absoluteString),
                    "headers": .object(["Authorization": .string("Bearer \(token)")]),
                ])
            ])
        ])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(config)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    // MARK: - Requests

    /// Answers one HTTP request: checks the token, then hands it to the token's MCP session.
    func respond(to request: HTTPRequest) async -> HTTPResponse {
        guard let token = Self.bearerToken(request), let scope = scopes[token] else {
            return .error(
                statusCode: 401, .invalidRequest("Unauthorized"),
                extraHeaders: [HTTPHeaderName.wwwAuthenticate: "Bearer"])
        }
        guard request.path?.split(separator: "?").first == "/mcp" else {
            return .error(statusCode: 404, .invalidRequest("Not Found"))
        }
        let session = await session(for: token, scope: scope, restart: Self.isInitialize(request.body))
        return await session.transport.handleRequest(request)
    }

    private func session(for token: String, scope: CommandScope, restart: Bool) async -> Session {
        if !restart, let existing = sessions[token] { return await existing.value }
        let previous = sessions[token]
        let table = table
        let task = Task<Session, Never> {
            if let previous { await previous.value.server.stop() }
            let transport = StatelessHTTPServerTransport()
            let server = await MCPTools.makeServer(table: table, scope: scope)
            try? await server.start(transport: transport)
            return Session(server: server, transport: transport)
        }
        sessions[token] = task
        return await task.value
    }

    static func bearerToken(_ request: HTTPRequest) -> String? {
        guard let value = request.header(HTTPHeaderName.authorization), value.lowercased().hasPrefix("bearer ") else {
            return nil
        }
        let token = value.dropFirst("bearer ".count).trimmingCharacters(in: .whitespaces)
        return token.isEmpty ? nil : token
    }

    static func isInitialize(_ body: Data?) -> Bool {
        guard let body, let message = try? JSONDecoder().decode([String: JSONValue].self, from: body) else {
            return false
        }
        return message["method"] == .string("initialize")
    }

    // MARK: - Connections

    private nonisolated func serve(_ connection: NWConnection) async {
        connection.start(queue: queue)
        var received = Data()
        var answer: Data
        while true {
            guard let chunk = await Self.receive(connection) else {
                connection.cancel()
                return
            }
            received.append(chunk)
            switch HTTPWire.parse(received) {
            case .incomplete: continue
            case .invalid(let status): answer = HTTPWire.serialize(status: status, headers: [:], body: nil)
            case .request(let request): answer = await Self.serialize(respond(to: request))
            }
            break
        }
        connection.send(content: answer, completion: .contentProcessed { _ in connection.cancel() })
    }

    private static func serialize(_ response: HTTPResponse) -> Data {
        if case .stream = response {
            return HTTPWire.serialize(status: 500, headers: [:], body: nil)
        }
        return HTTPWire.serialize(status: response.statusCode, headers: response.headers, body: response.bodyData)
    }

    /// The next bytes of the connection; `nil` when it ended before a full request arrived.
    private static func receive(_ connection: NWConnection) async -> Data? {
        await withCheckedContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
                if let data, !data.isEmpty, error == nil {
                    continuation.resume(returning: data)
                } else {
                    _ = isComplete
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func waitUntilReady(_ listener: NWListener, queue: DispatchQueue) async throws -> UInt16 {
        let pending = Mutex<CheckedContinuation<UInt16, any Error>?>(nil)
        return try await withCheckedThrowingContinuation { continuation in
            pending.withLock { $0 = continuation }
            listener.stateUpdateHandler = { state in
                let result: Result<UInt16, any Error>?
                switch state {
                case .ready: result = listener.port.map { .success($0.rawValue) } ?? .failure(URLError(.cannotFindHost))
                case .failed(let error): result = .failure(error)
                case .cancelled: result = .failure(CancellationError())
                default: result = nil
                }
                guard let result, let continuation = pending.withLock({ $0.take() }) else { return }
                continuation.resume(with: result)
            }
            listener.start(queue: queue)
        }
    }
}
