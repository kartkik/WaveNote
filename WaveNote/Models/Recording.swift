//
//  Recording.swift
//  WaveNote
//
//  Created by twixx on 09/06/26.
//

import Foundation

struct Recording: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var url: URL?
    let date: Date
    let duration: TimeInterval
    var transcript: String?
    var isTrialTranscript = false
    var transcriptLang: String?
    var isFavorited: Bool
    var notes = ""
    var tags: [String] = []
    var bookmarks: [AudioBookmark] = []
    var reminder: Date?
    var folder = ""
    var isPinned = false
    var isArchived = false
    var summary: String?
    var queuedForTranscription = false
    var actionItems: [NoteActionItem] = []
    var segments: [TranscriptSegment] = []

    init(id: UUID = UUID(), title: String, url: URL?, date: Date, duration: TimeInterval, isFavorited: Bool = false) {
        self.id = id
        self.title = title
        self.url = url
        self.date = date
        self.duration = duration
        self.isFavorited = isFavorited
    }


    private enum CodingKeys: String, CodingKey {
        case id, title, url, date, duration, transcript, isTrialTranscript, transcriptLang, isFavorited
        case notes, tags, bookmarks, reminder, folder, isPinned, isArchived, summary, segments, queuedForTranscription, actionItems
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        url = try values.decodeIfPresent(URL.self, forKey: .url)
        date = try values.decode(Date.self, forKey: .date)
        duration = try values.decode(TimeInterval.self, forKey: .duration)
        transcript = try values.decodeIfPresent(String.self, forKey: .transcript)
        isTrialTranscript = try values.decodeIfPresent(Bool.self, forKey: .isTrialTranscript) ?? false
        transcriptLang = try values.decodeIfPresent(String.self, forKey: .transcriptLang)
        isFavorited = try values.decodeIfPresent(Bool.self, forKey: .isFavorited) ?? false
        notes = try values.decodeIfPresent(String.self, forKey: .notes) ?? ""
        tags = try values.decodeIfPresent([String].self, forKey: .tags) ?? []
        bookmarks = try values.decodeIfPresent([AudioBookmark].self, forKey: .bookmarks) ?? []
        reminder = try values.decodeIfPresent(Date.self, forKey: .reminder)
        folder = try values.decodeIfPresent(String.self, forKey: .folder) ?? ""
        isPinned = try values.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isArchived = try values.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        summary = try values.decodeIfPresent(String.self, forKey: .summary)
        queuedForTranscription = try values.decodeIfPresent(Bool.self, forKey: .queuedForTranscription) ?? false
        actionItems = try values.decodeIfPresent([NoteActionItem].self, forKey: .actionItems) ?? []
        segments = try values.decodeIfPresent([TranscriptSegment].self, forKey: .segments) ?? []
    }

    var formattedDuration: String {
        let mins = Int(duration) / 60
        let secs = Int(duration) % 60
        return String(format: "%d:%02d", mins, secs)
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}


struct AudioBookmark: Identifiable, Codable, Equatable {
    var id = UUID()
    let time: TimeInterval
}

struct TranscriptSegment: Identifiable, Codable, Equatable {
    var id = UUID()
    let time: TimeInterval
    let text: String
    var end: TimeInterval?
}


struct NoteActionItem: Identifiable, Codable, Equatable {
    var id = UUID()
    let text: String
    var completed = false
}
