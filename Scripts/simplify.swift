import Foundation

let data = FileHandle.standardInput.readDataToEndOfFile()
guard let text = String(data: data, encoding: .utf8),
      let simplified = text.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false),
      let output = simplified.data(using: .utf8) else { exit(1) }
FileHandle.standardOutput.write(output)
