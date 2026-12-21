import Foundation
import _MediaGenerationKit

// Usage: dt-lora-import <source.safetensors> <output_lora_f16.ckpt> [--version <engine version>] [--scale <factor>]
// --version forces the base model version (e.g. "krea_2") when auto-detection fails.
// Prints one JSON line: {"version": "<engine model version>"} or {"error": "..."}
func emit(_ object: [String: Any]) {
  let data = try! JSONSerialization.data(withJSONObject: object)
  FileHandle.standardOutput.write(data)
  FileHandle.standardOutput.write("\n".data(using: .utf8)!)
}

var args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
  guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
  defer { args.removeSubrange(i...(i + 1)) }
  return args[i + 1]
}
let forcedVersion = option("--version")
let scale = option("--scale").flatMap(Double.init) ?? 1.0
guard args.count == 2 else {
  FileHandle.standardError.write(
    "usage: dt-lora-import <source> <output.ckpt> [--version v] [--scale s]\n".data(using: .utf8)!)
  exit(2)
}
var importer = LoRAImporter(file: URL(fileURLWithPath: args[0]))
if let forcedVersion {
  // ModelVersion lives in a module _MediaGenerationKit doesn't re-export; reach it through the property's type.
  func parse<T: RawRepresentable>(_: T?.Type, _ raw: String) -> T? where T.RawValue == String { T(rawValue: raw) }
  guard let v = parse(type(of: importer.version), forcedVersion) else {
    emit(["error": "Unknown model version \(forcedVersion)"])
    exit(1)
  }
  importer.version = v
}
do {
  try importer.import(to: URL(fileURLWithPath: args[1]), scaleFactor: scale)
  let versionJSON = try JSONEncoder().encode(importer.version)
  let version = try JSONSerialization.jsonObject(with: versionJSON, options: .fragmentsAllowed)
  emit(["version": version])
} catch {
  emit(["error": error.localizedDescription])
  exit(1)
}
