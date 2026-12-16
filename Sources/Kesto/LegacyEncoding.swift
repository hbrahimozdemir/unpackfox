import Foundation

/// UTF-8 bayrağı olmayan eski ZIP'lerdeki dosya adları için kodlama.
/// Windows'ta oluşturulan ZIP'ler, sistem diline göre DOS kod sayfası kullanır
/// (Türkçe CP857, Rusça CP866, Japonca Shift-JIS…). "Otomatik" arayüz diline göre seçer.
enum LegacyEncoding: String, CaseIterable, Identifiable {
    case auto, cp437, cp850, cp852, cp857, cp866, cp720, cp874, cp1258, shiftJIS, gbk, big5, cp949

    static let defaultsKey = "zipEncoding"
    var id: String { rawValue }

    static var selected: LegacyEncoding {
        LegacyEncoding(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .auto
    }

    /// "Otomatik" ise arayüz diline göre gerçek kodlama.
    static var current: LegacyEncoding {
        let sel = selected
        guard sel == .auto else { return sel }
        switch AppLanguage.current {
        case "tr", "az": return .cp857
        case "ru", "uk", "kk", "ky", "tt", "uz", "tk": return .cp866
        case "pl": return .cp852
        case "ar", "fa": return .cp720
        case "th": return .cp874
        case "vi": return .cp1258
        case "ja": return .shiftJIS
        case "zh-Hans": return .gbk
        case "zh-Hant": return .big5
        case "ko": return .cp949
        case "de", "fr", "es", "it", "nl", "pt-BR", "id": return .cp850
        default: return .cp437
        }
    }

    var displayName: String {
        switch self {
        case .auto: return L("Otomatik (arayüz diline göre)")
        case .cp437: return "DOS US (CP437)"
        case .cp850: return L("DOS Batı Avrupa (CP850)")
        case .cp852: return L("DOS Orta Avrupa (CP852)")
        case .cp857: return L("DOS Türkçe (CP857)")
        case .cp866: return L("DOS Kiril (CP866)")
        case .cp720: return L("DOS Arapça (CP720)")
        case .cp874: return L("Tayca (CP874)")
        case .cp1258: return L("Vietnamca (CP1258)")
        case .shiftJIS: return L("Japonca (Shift-JIS)")
        case .gbk: return L("Basitleştirilmiş Çince (GBK)")
        case .big5: return L("Geleneksel Çince (Big5)")
        case .cp949: return L("Korece (CP949)")
        }
    }

    var stringEncoding: String.Encoding {
        let cf: CFStringEncodings
        switch self {
        case .auto: return LegacyEncoding.current.stringEncoding
        case .cp437: cf = .dosLatinUS
        case .cp850: cf = .dosLatin1
        case .cp852: cf = .dosLatin2
        case .cp857: cf = .dosTurkish
        case .cp866: cf = .dosRussian
        case .cp720: cf = .dosArabic
        case .cp874: cf = .dosThai
        case .cp1258: cf = .windowsVietnamese
        case .shiftJIS: return .shiftJIS
        case .gbk: cf = .GB_18030_2000
        case .big5: cf = .big5
        case .cp949: cf = .dosKorean
        }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(cf.rawValue)))
    }
}
