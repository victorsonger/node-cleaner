import Foundation

enum AppLanguage: String, CaseIterable {
  case system
  case english = "en"
  case chinese = "zh-Hans"

  var identifier: String {
    guard self == .system else { return rawValue }
    for preference in Locale.preferredLanguages {
      switch Locale(identifier: preference).language.languageCode?.identifier {
      case "zh": return "zh-Hans"
      case "en": return "en"
      default: continue
      }
    }
    return "en"
  }

  var locale: Locale { Locale(identifier: identifier) }

  private static let bundles = Dictionary(
    uniqueKeysWithValues: [english, chinese].compactMap { language -> (String, Bundle)? in
      guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
        let bundle = Bundle(path: path)
      else { return nil }
      return (language.rawValue, bundle)
    })

  func text(_ key: String, _ arguments: CVarArg...) -> String {
    let format =
      Self.bundles[identifier]?.localizedString(forKey: key, value: key, table: nil) ?? key
    return arguments.isEmpty ? format : String(format: format, locale: locale, arguments: arguments)
  }

  func hostName(_ host: String) -> String { host == "独立进程" ? text("独立进程") : host }
}
