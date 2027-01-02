//
//  StacksService.swift
//  stacks
//
//  Created by jaydan on 12/9/21.
//

import Foundation
import Security

//let baseUrl = "https://stacks-tpzmh.ondigitalocean.app/v1/"
let baseUrl = "https://stacks-api-y2klm.ondigitalocean.app/v1/"  // Go app (production)
//let baseUrl = "http://127.0.0.1:5056/v1/"  // local Go server (simulator)

class StacksService {

    private static let tokenAccount = "com.smashcards.stacks.token"

    static func setToken(token:String) {
        let data = token.data(using: String.Encoding.utf8, allowLossyConversion: false)

        let query = [
            kSecClass as String       : kSecClassGenericPassword as String,
            kSecAttrAccount as String : tokenAccount,
            kSecValueData as String   : data! ] as [String : Any]

        SecItemDelete(query as CFDictionary)

        SecItemAdd(query as CFDictionary, nil)
    }

    private static func getToken() -> String? {
        let query = [
            kSecClass as String       : kSecClassGenericPassword,
            kSecAttrAccount as String : tokenAccount,
            kSecReturnData as String  : kCFBooleanTrue!,
            kSecMatchLimit as String  : kSecMatchLimitOne ] as [String : Any]

        var data: AnyObject? = nil

        let status: OSStatus = SecItemCopyMatching(query as CFDictionary, &data)

        if status == noErr {
            let str = String(decoding: data as! Data, as: UTF8.self)
            return str
        } else {
            return nil
        }
    }

    // MARK: - Endpoints

    static func loadData(completion:@escaping ([Stack]?) -> ()) {
        send(.get, "stacks/", completion: completion)
    }

    static func createStack(stack: Stack, completion:@escaping (Stack?) -> ()) {
        send(.post, "stacks/", body: stack, completion: completion)
    }

    static func addCard(stack: Stack, card: Card, completion:@escaping (Card?) -> ()) {
        send(.post, "stacks/\(stack.id)/cards", body: card, completion: completion)
    }

    static func patchCard(stack: Stack, card: Card, completion:@escaping (Card?) -> ()) {
        send(.patch, "stacks/\(stack.id)/cards", body: card, completion: completion)
    }

    static func getScores(completion:@escaping ([Score]?) -> ()) {
        send(.get, "scores", completion: completion)
    }

    static func putScore(score: Score, completion:@escaping (Score?) -> ()) {
        send(.put, "scores", body: score, completion: completion)
    }

    // Removes the stack from the current user's stacks (the server deletes only the
    // user/stack link; the stack and its cards stay for anyone else who has it).
    static func removeStack(stack: Stack, completion:@escaping (Bool) -> ()) {
        send(.delete, "stacks/\(stack.id)") { (result: NoContent?) in
            completion(result != nil)
        }
    }

    // MARK: - Request plumbing

    private enum Method: String {
        case get = "GET", post = "POST", patch = "PATCH", put = "PUT", delete = "DELETE"
    }

    // Builds an authorized JSON request, or returns nil if there's no token.
    private static func makeRequest(_ method: Method, _ path: String, body: Data? = nil) -> URLRequest? {
        guard let token = getToken(), let url = URL(string: baseUrl + path) else {
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "accept")

        if let bangBody = body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = bangBody
        }

        return request
    }

    // Placeholder body type so `send` can be called without a body.
    private struct NoBody: Encodable {}

    // Response type for endpoints that reply with no body (e.g. 204 No Content).
    private struct NoContent: Decodable {}

    // Encodes `body` (if any) as JSON, sends the request, and calls `completion` on the
    // main queue with the decoded response, or nil on a missing token, encode error,
    // transport error, non-2xx status, or decode error.
    private static func send<Body: Encodable, Response: Decodable>(_ method: Method, _ path: String,
                                                                   body: Body? = nil as NoBody?,
                                                                   completion: @escaping (Response?) -> ()) {
        let label = "\(method.rawValue) \(path)"

        var data: Data? = nil
        if let bangBody = body {
            do {
                data = try JSONEncoder().encode(bangBody)
            } catch {
                print("\(label): couldn't encode body: \(error)")
                completion(nil)
                return
            }
        }

        guard let request = makeRequest(method, path, body: data) else {
            completion(nil)
            return
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            var result: Response? = nil

            if let bangError = error {
                print("\(label): \(bangError)")
            } else if let bangResponse = response as? HTTPURLResponse,
                      !(200...299).contains(bangResponse.statusCode) {
                print("\(label) failed with HTTP \(bangResponse.statusCode)")
            } else if Response.self == NoContent.self {
                result = NoContent() as? Response
            } else if let bangData = data {
                do {
                    result = try JSONDecoder().decode(Response.self, from: bangData)
                } catch {
                    print("\(label): couldn't decode response: \(error)")
                }
            }

            DispatchQueue.main.async
            {
                completion(result)
            }
        }.resume()
    }

}
