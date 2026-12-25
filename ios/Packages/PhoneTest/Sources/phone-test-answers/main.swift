import Foundation
import PhoneTest

// swift run --package-path ios/Packages/PhoneTest phone-test-answers <shared file>
guard CommandLine.arguments.count == 2,
  let text = try? String(
    contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]), encoding: .utf8),
  text.hasPrefix(Report.header)
else {
  print("usage: phone-test-answers <file shared from the phone test>")
  exit(1)
}
print(Report.table(text), terminator: "")
