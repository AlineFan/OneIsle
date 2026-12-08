import Foundation
import Observation

enum InterfaceLanguage:String,CaseIterable {
    case chinese = "zh-Hans", english = "en"
    var title:String {self == .chinese ? "中文":"English"}
    var locale:Locale {Locale(identifier:rawValue)}
}

@Observable final class AppLanguage {
    static let shared=AppLanguage()
    static let changed=Notification.Name("OneIsle.languageChanged")
    private let defaults:UserDefaults
    var language:InterfaceLanguage {
        didSet {
            guard language != oldValue else{return}
            defaults.set(language.rawValue,forKey:"OneIsle.interfaceLanguage")
            NotificationCenter.default.post(name:Self.changed,object:nil)
        }
    }
    init(defaults:UserDefaults = .standard) {
        self.defaults=defaults
        language=InterfaceLanguage(rawValue:defaults.string(forKey:"OneIsle.interfaceLanguage") ?? "") ?? .chinese
    }
}

enum Localization {
    private static let argumentPattern=try! NSRegularExpression(pattern:"\\{([0-9]+)\\}")
    static let bundles:[InterfaceLanguage:Bundle]=Dictionary(uniqueKeysWithValues:InterfaceLanguage.allCases.compactMap {language in
        guard let path=Bundle.module.path(forResource:language.rawValue,ofType:"lproj"),let bundle=Bundle(path:path) else{return nil}
        return (language,bundle)
    })
    static func text(_ key:String,arguments:[Any]=[],language:InterfaceLanguage)->String {
        let template=bundles[language]?.localizedString(forKey:key,value:key,table:nil) ?? key
        // Substitute in one pass: user text containing {0}, quotes or % is never reinterpreted.
        let result=NSMutableString(string:template)
        for match in argumentPattern.matches(in:template,range:NSRange(location:0,length:result.length)).reversed() {
            let index=Int((template as NSString).substring(with:match.range(at:1)))!
            if arguments.indices.contains(index) {result.replaceCharacters(in:match.range,with:String(describing:arguments[index]))}
        }
        return result as String
    }
}

func L(_ key:String,_ arguments:Any...)->String {
    Localization.text(key,arguments:arguments,language:AppLanguage.shared.language)
}
