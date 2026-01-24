import Foundation

/// Tool for searching Wikipedia and retrieving article summaries
/// Uses the Wikipedia REST API (no API key required)
final class WikipediaSearchTool: Tool {
    // MARK: - Tool Protocol

    let name = "web_search"
    let description = "Search Wikipedia for information on a topic. Returns a summary of the most relevant article."
    let argsSchema = """
    {"query": "string (required) - The search term or topic"}
    """
    let requiresNetwork = true

    // MARK: - Properties

    private let session: URLSession
    private let timeout: TimeInterval = 10.0

    // MARK: - Initialization

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Tool Execution

    func run(args: [String: Any]) async throws -> String {
        guard let query = args["query"] as? String, !query.isEmpty else {
            throw ToolError.invalidArguments("Missing or empty 'query' argument")
        }

        // Check network availability
        guard await isNetworkAvailable() else {
            throw ToolError.networkUnavailable
        }

        // Detect language from query (simple heuristic)
        let language = detectLanguage(from: query)

        // Search Wikipedia
        do {
            let summary = try await searchWikipedia(query: query, language: language)
            return summary
        } catch {
            // Try alternative language if first fails
            let altLanguage: String = language == "de" ? "en" : "de"
            do {
                let summary = try await searchWikipedia(query: query, language: altLanguage)
                return summary
            } catch {
                throw ToolError.executionFailed("Could not find information about '\(query)'. \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Private Methods

    private func searchWikipedia(query: String, language: String) async throws -> String {
        // First, search for the page
        let searchURL = buildSearchURL(query: query, language: language)

        let (searchData, searchResponse) = try await session.data(from: searchURL)

        guard let httpResponse = searchResponse as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw ToolError.executionFailed("Wikipedia search failed")
        }

        // Parse search results
        guard let searchResult = try? JSONSerialization.jsonObject(with: searchData) as? [String: Any],
              let pages = searchResult["pages"] as? [[String: Any]],
              let firstPage = pages.first,
              let pageTitle = firstPage["title"] as? String else {
            throw ToolError.executionFailed("No results found for '\(query)'")
        }

        // Get the summary for the top result
        let summaryURL = buildSummaryURL(title: pageTitle, language: language)

        let (summaryData, summaryResponse) = try await session.data(from: summaryURL)

        guard let httpSummaryResponse = summaryResponse as? HTTPURLResponse,
              httpSummaryResponse.statusCode == 200 else {
            throw ToolError.executionFailed("Could not retrieve article summary")
        }

        // Parse summary
        guard let summaryResult = try? JSONSerialization.jsonObject(with: summaryData) as? [String: Any] else {
            throw ToolError.executionFailed("Failed to parse Wikipedia response")
        }

        return formatSummary(summaryResult, title: pageTitle, language: language)
    }

    private func buildSearchURL(query: String, language: String) -> URL {
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let urlString = "https://\(language).wikipedia.org/w/rest.php/v1/search/page?q=\(encodedQuery)&limit=1"
        return URL(string: urlString)!
    }

    private func buildSummaryURL(title: String, language: String) -> URL {
        let encodedTitle = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
        let urlString = "https://\(language).wikipedia.org/api/rest_v1/page/summary/\(encodedTitle)"
        return URL(string: urlString)!
    }

    private func formatSummary(_ result: [String: Any], title: String, language: String) -> String {
        let extract = result["extract"] as? String ?? "No summary available."
        let description = result["description"] as? String

        var formatted = "Wikipedia: \(title)\n"

        if let desc = description {
            formatted += "(\(desc))\n"
        }

        formatted += "\n\(extract)"

        // Truncate if too long (to save context)
        if formatted.count > 1000 {
            formatted = String(formatted.prefix(1000)) + "..."
        }

        return formatted
    }

    private func detectLanguage(from text: String) -> String {
        // Simple heuristic: check for German-specific characters and words
        let germanIndicators = ["ä", "ö", "ü", "ß", " der ", " die ", " das ", " und ", " ist "]

        let lowercased = text.lowercased()
        for indicator in germanIndicators {
            if lowercased.contains(indicator) {
                return "de"
            }
        }

        return "en"
    }

    private func isNetworkAvailable() async -> Bool {
        // Simple connectivity check
        guard let url = URL(string: "https://www.wikipedia.org") else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 5.0

        do {
            let (_, response) = try await session.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
}

// MARK: - DuckDuckGo Instant Answer Tool (Alternative)

/// Alternative tool using DuckDuckGo Instant Answers API
/// Note: This API has limitations and may not always return results
final class DuckDuckGoSearchTool: Tool {
    let name = "quick_search"
    let description = "Quick search for factual information using DuckDuckGo Instant Answers."
    let argsSchema = """
    {"query": "string (required) - The search query"}
    """
    let requiresNetwork = true

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func run(args: [String: Any]) async throws -> String {
        guard let query = args["query"] as? String, !query.isEmpty else {
            throw ToolError.invalidArguments("Missing or empty 'query' argument")
        }

        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let urlString = "https://api.duckduckgo.com/?q=\(encodedQuery)&format=json&no_html=1&skip_disambig=1"

        guard let url = URL(string: urlString) else {
            throw ToolError.executionFailed("Invalid URL")
        }

        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw ToolError.executionFailed("DuckDuckGo search failed")
        }

        guard let result = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ToolError.executionFailed("Failed to parse response")
        }

        // Try to get Abstract (main answer)
        if let abstract = result["Abstract"] as? String, !abstract.isEmpty {
            let source = result["AbstractSource"] as? String ?? "DuckDuckGo"
            return "[\(source)] \(abstract)"
        }

        // Try to get Answer (direct answer)
        if let answer = result["Answer"] as? String, !answer.isEmpty {
            return answer
        }

        // Try to get Definition
        if let definition = result["Definition"] as? String, !definition.isEmpty {
            return definition
        }

        throw ToolError.executionFailed("No instant answer available for '\(query)'. Try a more specific query.")
    }
}
