//
//  TinyASRTests.swift
//  TranscribeTests
//
//  Covers the pure pieces of the TinyASR integration:
//  word joining, gzip unpacking of downloaded model files, pack lookup,
//  and language selection within a pack.
//

import Testing
import Foundation
@testable import Transcribe

@MainActor
struct TinyASRTests {

    @Test func wordJoiningSpacesBetweenWords() {
        let words = [
            TinyASRWord(text: "Hello,", start: 0.0, end: 0.3, join: nil),
            TinyASRWord(text: "world", start: 0.3, end: 0.6, join: nil)
        ]
        #expect(TinyASREngine.join(words: words) == "Hello, world")
    }

    @Test func wordJoiningRespectsJoinFlag() {
        // tinypar inserts "\n"/"\n\n" words with join=true:
        // append directly, no space before them.
        let words = [
            TinyASRWord(text: "First", start: 0.0, end: 0.3, join: nil),
            TinyASRWord(text: "\n\n", start: 0.3, end: 0.3, join: true),
            TinyASRWord(text: "Second", start: 0.4, end: 0.7, join: nil)
        ]
        #expect(TinyASREngine.join(words: words) == "First\n\n Second")
    }

    @Test func wordJoiningEmpty() {
        #expect(TinyASREngine.join(words: []) == "")
    }

    @Test func gunzipRoundtrip() throws {
        // gzip.compress(b"TinyASR model store gunzip roundtrip test payload. " * 40, mtime=0)
        let base64 =
            "H4sIAAAAAAAA/wvJzKt0DA5SyM1PSc1RKC7JL0pVSC/Nq8osUCjKL81LKSkCskpSi0sU" +
            "ChIrc/ITU/QUQka1jGoZ1TKqZVTLqJZRLUNTCwDFWZ1t+AcAAA=="
        let gzipped = try #require(Data(base64Encoded: base64))
        let expected = String(repeating: "TinyASR model store gunzip roundtrip test payload. ", count: 40)
        let unpacked = try TinyASRModelStore.gunzip(gzipped)
        #expect(String(bytes: unpacked, encoding: .utf8) == expected)
    }

    @Test func gunzipRejectsEmptyInput() {
        #expect(throws: TinyASRModelStoreError.self) {
            _ = try TinyASRModelStore.gunzip(Data())
        }
    }

    @Test func packLookupAndDefaults() {
        #expect(TinyASRPacks.pack(forID: "hi-mr-ur").defaultLanguage == "hi")
        #expect(TinyASRPacks.pack(forID: "no-such-pack").id == TinyASRPacks.defaultPack.id)
        #expect(TinyASRPacks.defaultPack.defaultLanguage == "en")
        #expect(TinyASRPacks.english.fileName == "en-ru-uk.tzf")
    }

    @Test func packListsOneEntryPerBaseLanguage() {
        // en-ru-uk: three base languages, in model order.
        #expect(TinyASRPacks.english.selectableLanguages == ["en", "ru", "uk"])
        // hi-mr-ur names Deva variants of hi/mr; those collapse into one row each.
        #expect(TinyASRPacks.hindi.selectableLanguages == ["hi", "mr", "ur"])
        #expect(TinyASRPacks.european.selectableLanguages == ["en", "es", "it", "pt"])
    }

    @Test func packSupportsOnlyItsOwnLanguages() {
        #expect(TinyASRPacks.english.supports(language: "en"))
        #expect(TinyASRPacks.english.supports(language: "UK"))
        #expect(TinyASRPacks.english.supports(language: "ru"))
        #expect(!TinyASRPacks.english.supports(language: "hi-Deva"))
        #expect(TinyASRPacks.hindi.supports(language: "hi-Deva"))
        #expect(TinyASRPacks.european.supports(language: "en"))
        #expect(TinyASRPacks.european.supports(language: "pt"))
    }

    @Test func manifestResolvesHighestVersionTheLibrarySupports() throws {
        let fallback = URL(string: "https://example.com/fallback.tzf.gz")!
        let manifest: [(model: String, version: Int)] = [
            ("https://hf/models/en.tzf.gz", 10),
            ("https://hf/models/en.tzf.gz", 11),   // needs a newer library
            ("https://hf/models/other.tzf.gz", 12)
        ]

        // Library v10: must use v10, NOT throw on the newer v11 entry.
        let url = try TinyASRModelStore.resolveURL(
            for: "en.tzf.gz", manifest: manifest, libraryVersion: 10, fallback: fallback
        )
        #expect(url.absoluteString == "https://hf/models/en.tzf.gz")
    }

    @Test func manifestPicksNewestUsableWhenSeveralFit() throws {
        let fallback = URL(string: "https://example.com/fallback.tzf.gz")!
        let manifest: [(model: String, version: Int)] = [
            ("https://hf/models/v9/en.tzf.gz", 9),
            ("https://hf/models/v10/en.tzf.gz", 10)
        ]
        let url = try TinyASRModelStore.resolveURL(
            for: "en.tzf.gz", manifest: manifest, libraryVersion: 10, fallback: fallback
        )
        #expect(url.absoluteString == "https://hf/models/v10/en.tzf.gz")
    }

    @Test func manifestThrowsWhenNoVersionIsUsable() {
        let fallback = URL(string: "https://example.com/fallback.tzf.gz")!
        let manifest: [(model: String, version: Int)] = [
            ("https://hf/models/en.tzf.gz", 11)
        ]
        #expect(throws: TinyASRModelStoreError.self) {
            _ = try TinyASRModelStore.resolveURL(
                for: "en.tzf.gz", manifest: manifest, libraryVersion: 10, fallback: fallback
            )
        }
    }

    @Test func manifestFallsBackWhenFileNotListed() throws {
        let fallback = URL(string: "https://example.com/fallback.tzf.gz")!
        let url = try TinyASRModelStore.resolveURL(
            for: "unlisted.tzf.gz", manifest: [], libraryVersion: 10, fallback: fallback
        )
        #expect(url == fallback)
    }

    @Test func storedLanguageFallsBackToPackDefault() {
        // A language stored for one pack must not leak into another pack.
        let defaults = UserDefaults.standard
        let key = RecognitionEngine.languageDefaultsKey
        let original = defaults.string(forKey: key)
        defer {
            if let original {
                defaults.set(original, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        defaults.set("hi", forKey: key)
        #expect(RecognitionEngine.currentLanguage(for: TinyASRPacks.hindi) == "hi")
        #expect(RecognitionEngine.currentLanguage(for: TinyASRPacks.english) == "en")

        defaults.set("ru", forKey: key)
        #expect(RecognitionEngine.currentLanguage(for: TinyASRPacks.english) == "ru")
    }
}
