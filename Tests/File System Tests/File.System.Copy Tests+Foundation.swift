#if canImport(Darwin) && canImport(Foundation)
    import Foundation

    extension `File.System.Copy Tests` {

        enum Fixture {

            /// What FileManager reported; it throws untyped errors.
            struct Failure: Swift.Error {
                let reason: Swift.String
            }

            static func createDirectory(_ path: Swift.String) throws(Failure) {
                do {
                    try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: false)
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func exists(_ path: Swift.String) -> Bool {
                FileManager.default.fileExists(atPath: path)
            }

            static func link(_ path: Swift.String, to target: Swift.String) throws(Failure) {
                do {
                    try FileManager.default.createSymbolicLink(atPath: path, withDestinationPath: target)
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func contents(_ path: Swift.String) throws(Failure) -> [UInt8] {
                do {
                    return [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func isSymbolicLink(_ path: Swift.String) throws(Failure) -> Bool {
                do {
                    return try FileManager.default.attributesOfItem(atPath: path)[.type] as? FileAttributeType == .typeSymbolicLink
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func destination(_ path: Swift.String) throws(Failure) -> Swift.String {
                do {
                    return try FileManager.default.destinationOfSymbolicLink(atPath: path)
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func setPermissions(_ permissions: Int, _ path: Swift.String) throws(Failure) {
                do {
                    try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: path)
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func setModification(_ secondsSince1970: Double, _ path: Swift.String) throws(Failure) {
                do {
                    try FileManager.default.setAttributes(
                        [.modificationDate: Date(timeIntervalSince1970: secondsSince1970)],
                        ofItemAtPath: path
                    )
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func permissions(_ path: Swift.String) throws(Failure) -> Int? {
                do {
                    return try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func modification(_ path: Swift.String) throws(Failure) -> Double? {
                do {
                    return (try FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date)?.timeIntervalSince1970
                } catch {
                    throw Failure(reason: "\(error)")
                }
            }

            static func now() -> Double {
                Date().timeIntervalSince1970
            }
        }
    }
#endif
