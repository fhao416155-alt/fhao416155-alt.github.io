import UIKit
import Vision

/// Result of reading the printed text on a ticket / receipt photo.
struct TicketTextSuggestion {
    var category: TicketCategory?
    var title: String?
    var note: String?
}

/// On-device, offline text recognition (Vision) for ticket photos, plus simple
/// keyword rules that guess the category, a title (e.g. a route) and a short note.
enum TicketTextRecognizer {

    private struct Line {
        let text: String
        let box: CGRect      // normalized, origin bottom-left (Vision)
        let confidence: Float
        var height: CGFloat { box.height }
    }

    /// Recognizes text on a background queue. Tries the image as given and, if that
    /// yields little text, the three other quarter turns (sideways tickets).
    static func recognize(_ image: UIImage) async -> TicketTextSuggestion? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: recognizeSync(image))
            }
        }
    }

    static func recognizeSync(_ image: UIImage) -> TicketTextSuggestion? {
        var best: [Line] = []
        var bestScore: Float = 0
        for turns in [0, 1, 3, 2] {
            let candidate = turns == 0 ? PhotoImportService.upright(image) : image.rotatedClockwise(quarterTurns: turns)
            let lines = recognizeLines(candidate)
            let score = lines.reduce(Float(0)) { $0 + $1.confidence * Float($1.text.count) }
            if score > bestScore {
                bestScore = score
                best = lines
            }
            // Good read on the first orientation: skip the extra passes.
            if turns == 0 && lines.count >= 3 && score > 6 { break }
        }
        guard !best.isEmpty else { return nil }
        return analyze(best)
    }

    private static func recognizeLines(_ image: UIImage) -> [Line] {
        guard let cgImage = image.cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "ja-JP", "en-US"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        let observations = request.results ?? []
        return observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, candidate.confidence >= 0.3 else { return nil }
            return Line(text: text, box: observation.boundingBox, confidence: candidate.confidence)
        }
    }

    // MARK: - Analysis

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        let upper = text.uppercased()
        return keywords.contains { upper.contains($0.uppercased()) }
    }

    private static let trainWords = ["駅", "JR", "江ノ電", "江之电", "江之電", "乗車券", "乘车券", "乗车券", "切符", "一日券", "1日券",
                                     "新幹線", "新干线", "地下鉄", "地铁", "特急", "電鉄", "电铁", "鉄道", "铁道", "電車", "电车",
                                     "バス", "巴士", "きっぷ", "乗車", "指定席", "自由席", "普通", "急行", "のぞみ", "ひかり", "こだま",
                                     "RAIL", "TRAIN", "METRO", "SUBWAY", "EXPRESS", "TICKET GATE"]
    private static let shrineWords = ["神社", "神宮", "神宫", "大社", "御朱印", "拝観", "拜观", "拜觀", "おみくじ", "御神籤", "鳥居", "鸟居",
                                      "参拝", "参拜", "奉納", "初穂料", "寺", "宮", "宫", "SHRINE", "TEMPLE"]
    private static let cafeWords = ["CAFE", "CAFÉ", "COFFEE", "珈琲", "コーヒー", "喫茶", "抹茶", "LATTE", "ラテ", "カフェ", "咖啡",
                                    "レストラン", "TEA", "紅茶", "スイーツ", "BAKERY", "ベーカリー"]

    /// Lines that are just phone numbers, codes, dates or noise.
    private static func isNoise(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count < 2 { return true }
        let letters = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) || isCJK($0) }
        if letters.isEmpty {
            // digits / symbols only: keep prices, drop phone numbers and codes
            return true
        }
        if containsAny(trimmed, ["TEL", "電話", "电话"]) { return true }
        let digits = trimmed.filter { $0.isNumber }.count
        if digits >= 8 && digits * 2 >= trimmed.count { return true }
        return false
    }

    private static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF: return true
        default: return false
        }
    }

    private static func clean(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        t = t.replacingOccurrences(of: "⇒", with: "→")
        t = t.replacingOccurrences(of: "->", with: "→")
        t = t.replacingOccurrences(of: "➡", with: "→")
        t = t.replacingOccurrences(of: "➜", with: "→")
        if t.count > 24 { t = String(t.prefix(24)) }
        return t
    }

    private static func price(in lines: [Line]) -> String? {
        let pattern = "(¥|￥)\\s?[0-9][0-9,]{1,7}|[0-9][0-9,]{1,7}\\s?円"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        for line in lines {
            let text = line.text
            let range = NSRange(text.startIndex..., in: text)
            if let match = regex.firstMatch(in: text, range: range), let r = Range(match.range, in: text) {
                return String(text[r]).replacingOccurrences(of: " ", with: "")
            }
        }
        return nil
    }

    /// Finds "A → B" either inside one line or as two station lines around a separator.
    private static func route(in lines: [Line]) -> String? {
        for line in lines {
            let text = clean(line.text)
            guard text.contains("→") else { continue }
            let parts = text.components(separatedBy: "→").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if parts.count >= 2 {
                return "\(stripStationNoise(parts[0])) → \(stripStationNoise(parts[1]))"
            }
        }
        // "鎌倉" / "↓" / "江ノ島" on separate lines
        let separators = ["↓", "｜", "|", "―", "—", "～", "〜", "から"]
        for (index, line) in lines.enumerated() where index > 0 && index + 1 < lines.count {
            let t = line.text.trimmingCharacters(in: .whitespaces)
            if separators.contains(t) || t == "↓" {
                let from = lines[index - 1].text
                let to = lines[index + 1].text
                if !isNoise(from) && !isNoise(to) {
                    return "\(stripStationNoise(clean(from))) → \(stripStationNoise(clean(to)))"
                }
            }
        }
        return nil
    }

    private static func stripStationNoise(_ text: String) -> String {
        var t = text
        for prefix in ["から", "ゆき", "行き"] {
            if t.hasPrefix(prefix) { t.removeFirst(prefix.count) }
        }
        return t.trimmingCharacters(in: .whitespaces)
    }

    private static func analyze(_ rawLines: [Line]) -> TicketTextSuggestion? {
        // Reading order: top to bottom.
        let lines = rawLines.sorted { $0.box.midY > $1.box.midY }
        let allText = lines.map { $0.text }.joined(separator: " ")

        var trainScore = trainWords.filter { containsAny(allText, [$0]) }.count
        if allText.contains("→") || allText.contains("⇒") { trainScore += 1 }
        let shrineScore = shrineWords.filter { containsAny(allText, [$0]) }.count
        var cafeScore = cafeWords.filter { containsAny(allText, [$0]) }.count
        if containsAny(allText, ["合計", "合计", "小計", "お預り", "お釣り", "領収"]) && cafeScore > 0 { cafeScore += 1 }

        let category: TicketCategory
        if trainScore > 0 && trainScore >= shrineScore && trainScore >= cafeScore {
            category = .train
        } else if shrineScore > 0 && shrineScore >= cafeScore {
            category = .shrine
        } else if cafeScore > 0 {
            category = .cafe
        } else {
            category = .other
        }

        let useful = lines.filter { !isNoise($0.text) }
        guard !useful.isEmpty else { return nil }

        var title: String?
        var noteParts: [String] = []

        switch category {
        case .train:
            if let route = route(in: lines) {
                title = route
            } else if let named = useful.first(where: { containsAny($0.text, ["乗車券", "一日券", "1日券", "切符", "きっぷ", "新幹線", "特急", "パス", "PASS"]) }) {
                title = clean(named.text)
            }
        case .shrine:
            if let named = useful.first(where: { containsAny($0.text, shrineWords) }) {
                title = clean(named.text)
            }
        case .cafe:
            if let named = useful.first(where: { containsAny($0.text, cafeWords) }) {
                title = clean(named.text)
            }
        case .other:
            break
        }

        // Fallback title: the most prominent line (largest text, higher up wins ties).
        let prominent = useful.sorted { a, b in
            if abs(a.height - b.height) > 0.006 { return a.height > b.height }
            return a.box.midY > b.box.midY
        }
        if title == nil || title?.isEmpty == true {
            title = prominent.first.map { clean($0.text) }
        }

        // Note: price first, then the next most prominent different line.
        if let price = price(in: lines) { noteParts.append(price) }
        if let extra = prominent.first(where: { clean($0.text) != title && !(title ?? "").contains(clean($0.text)) }) {
            let text = clean(extra.text)
            if !noteParts.contains(text) { noteParts.append(text) }
        }
        let note = noteParts.joined(separator: " · ")

        return TicketTextSuggestion(
            category: category,
            title: (title?.isEmpty ?? true) ? nil : title,
            note: note.isEmpty ? nil : note
        )
    }
}
