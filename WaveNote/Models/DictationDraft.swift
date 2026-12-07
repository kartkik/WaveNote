import Foundation

enum DictationDraft {
    static func compose(draft: String, spoken: String) -> String {
        let phrase = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !phrase.isEmpty else { return draft }
        guard !draft.isEmpty else { return phrase }
        return draft + (draft.last?.isWhitespace == true ? "" : " ") + phrase
    }
}
