//
//  MarkovEngine.swift
//  Markov_bot
//
//  Created by Wilhelm Friedrich on 12/9/26.
//



import Foundation
import Combine
import NaturalLanguage

// MARK: - 支持的语言

enum BotLanguage: String, CaseIterable, Identifiable, Codable {

    case auto = "auto"
    case chinese = "zh-Hans"
    case english = "en"
    case german = "de"
    case french = "fr"
    case japanese = "ja"
    case russian = "ru"
    case spanish = "es"
    case korean = "ko"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .auto: return "🌐 自动识别"
        case .chinese: return "🇨🇳 中文"
        case .english: return "🇺🇸 English"
        case .german: return "🇩🇪 Deutsch"
        case .french: return "🇫🇷 Français"
        case .japanese: return "🇯🇵 日本語"
        case .russian: return "🇷🇺 Русский"
        case .spanish: return "🇪🇸 Español"
        case .korean: return "🇰🇷 한국어"
        }
    }

    var characterBased: Bool {
        self == .chinese || self == .japanese
    }
}

// MARK: - 马尔可夫链引擎

final class MarkovEngine: ObservableObject {

    typealias Chain = [[String]: [String: Int]]

    @Published private(set) var order = 3
    @Published private(set) var stateCount = 0
    @Published private(set) var corpus: [String] = []

    @Published var language: BotLanguage = .auto
    @Published private(set) var detectedLanguage: BotLanguage = .chinese

    private var chains: [BotLanguage: Chain] = [:]
    private var languageCorpora: [BotLanguage: [String]] = [:]

    private let start = "<START>"
    private let end = "<END>"
    private let storageKey = "MultilingualMarkovCorpus"

    // MARK: - 默认多语言语料

    private let defaultCorpus: [BotLanguage: [String]] = [

        .chinese: [
            "你好，很高兴认识你。",
            "你好，今天过得怎么样？",
            "今天的天气真不错。",
            "我喜欢学习人工智能。",
            "我喜欢学习新的知识。",
            "编程是一件有趣的事情。",
            "人工智能可以改变我们的生活。",
            "很高兴和你聊天。",
            "希望你今天过得开心。",
            "再见，期待下次见面。"
        ],

        .english: [
            "Hello! Nice to meet you.",
            "Hello! How are you today?",
            "Good morning! Have a nice day.",
            "I enjoy learning new things.",
            "I enjoy learning about computers.",
            "Artificial intelligence is fascinating.",
            "Programming is a wonderful hobby.",
            "I hope you are doing well.",
            "It is nice to talk with you.",
            "Goodbye! See you next time."
        ],

        .german: [
            "Hallo! Schön, dich kennenzulernen.",
            "Guten Morgen! Wie geht es dir?",
            "Guten Tag! Wie war dein Tag?",
            "Ich lerne gerne neue Dinge.",
            "Ich interessiere mich für Informatik.",
            "Programmieren macht mir Spaß.",
            "Künstliche Intelligenz ist interessant.",
            "Heute ist ein schöner Tag.",
            "Ich wünsche dir einen schönen Tag.",
            "Auf Wiedersehen! Bis bald."
        ],

        .french: [
            "Bonjour ! Comment vas-tu ?",
            "Bonjour ! Ravi de te rencontrer.",
            "Je suis heureux de te parler.",
            "J'aime apprendre de nouvelles choses.",
            "J'aime apprendre les langues.",
            "La programmation est intéressante.",
            "Passe une excellente journée.",
            "Au revoir et à bientôt !"
        ],

        .japanese: [
            "こんにちは！はじめまして。",
            "おはようございます。",
            "今日はいい天気ですね。",
            "プログラミングが好きです。",
            "人工知能に興味があります。",
            "新しいことを学ぶのが好きです。",
            "お話しできて嬉しいです。",
            "また会いましょう。"
        ],

        .russian: [
            "Привет! Как дела?",
            "Здравствуйте! Приятно познакомиться.",
            "Доброе утро! Хорошего дня.",
            "Мне нравится учиться.",
            "Мне нравится программирование.",
            "Искусственный интеллект очень интересен.",
            "Рад с тобой поговорить.",
            "До свидания! До скорой встречи."
        ],

        .spanish: [
            "¡Hola! ¿Cómo estás?",
            "¡Hola! Mucho gusto.",
            "Buenos días. Que tengas un buen día.",
            "Me gusta aprender cosas nuevas.",
            "Me gusta aprender idiomas.",
            "La programación es interesante.",
            "Espero que estés bien.",
            "¡Adiós! Hasta pronto."
        ],

        .korean: [
            "안녕하세요! 반갑습니다.",
            "오늘 기분이 어떠세요?",
            "오늘은 좋은 날입니다.",
            "저는 새로운 것을 배우는 것을 좋아합니다.",
            "저는 프로그래밍을 좋아합니다.",
            "인공지능은 흥미로운 기술입니다.",
            "좋은 하루 보내세요.",
            "다음에 또 만나요."
        ]
    ]

    // MARK: - 初始化

    init() {
        languageCorpora = defaultCorpus

        if let data = UserDefaults.standard.data(
            forKey: storageKey
        ),
        let saved = try? JSONDecoder().decode(
            [BotLanguage: [String]].self,
            from: data
        ) {
            languageCorpora = saved
        } else if let oldCorpus = UserDefaults.standard
            .stringArray(forKey: "MarkovBotCorpus") {

            // 保留旧版本的语料
            for text in oldCorpus {
                let lang = detectLanguage(text)
                if !(languageCorpora[lang] ?? []).contains(text) {
                    languageCorpora[lang, default: []].append(text)
                }
            }

            save()
        }

        rebuild()
    }

    // MARK: - 自动识别语言

    func detectLanguage(_ text: String) -> BotLanguage {

        let recognizer = NLLanguageRecognizer()

        recognizer.languageConstraints = [
            .simplifiedChinese,
            .traditionalChinese,
            .english,
            .german,
            .french,
            .japanese,
            .russian,
            .spanish,
            .korean
        ]

        recognizer.processString(text)

        guard let detected = recognizer.dominantLanguage else {
            return detectedLanguage
        }

        if detected == .traditionalChinese {
            return .chinese
        }

        return BotLanguage(rawValue: detected.rawValue)
            ?? detectedLanguage
    }

    // MARK: - 多语言分词

    private func tokenize(
        _ text: String,
        language: BotLanguage
    ) -> [String] {

        if language.characterBased {
            return text.map { String($0) }
        }

        // 保留单词、数字和标点符号
        let pattern = #"[\p{L}\p{M}\p{N}]+(?:['’\-][\p{L}\p{M}\p{N}]+)*|[^\s]"#

        guard let regex = try? NSRegularExpression(
            pattern: pattern
        ) else {
            return text.split(separator: " ").map(String.init)
        }

        let range = NSRange(
            text.startIndex..<text.endIndex,
            in: text
        )

        return regex.matches(in: text, range: range)
            .compactMap { match in
                guard let r = Range(match.range, in: text) else {
                    return nil
                }
                return String(text[r])
            }
    }

    // MARK: - 训练模型

    private func rebuild() {

        chains.removeAll()

        for (lang, texts) in languageCorpora {

            var chain: Chain = [:]

            for text in texts {

                let tokens = tokenize(
                    text,
                    language: lang
                )

                guard !tokens.isEmpty else {
                    continue
                }

                let words =
                    Array(repeating: start, count: order)
                    + tokens
                    + [end]

                for i in 0..<(words.count - order) {

                    let state = Array(
                        words[i..<(i + order)]
                    )

                    let next = words[i + order]

                    chain[state, default: [:]][next, default: 0] += 1
                }
            }

            chains[lang] = chain
        }

        corpus = languageCorpora.values.flatMap { $0 }

        stateCount = chains.values.reduce(0) {
            $0 + $1.count
        }
    }

    func setOrder(_ value: Int) {
        order = min(5, max(1, value))
        rebuild()
    }

    func corpusCount(for lang: BotLanguage) -> Int {
        languageCorpora[lang]?.count ?? 0
    }

    // MARK: - 概率采样

    private func sample(
        _ options: [String: Int]
    ) -> String {

        let total = options.values.reduce(0, +)

        guard total > 0 else {
            return end
        }

        var random = Int.random(in: 0..<total)

        for (word, count) in options {

            if random < count {
                return word
            }

            random -= count
        }

        return end
    }

    // MARK: - 文本格式化

    private func format(
        _ tokens: [String],
        language: BotLanguage
    ) -> String {

        if language.characterBased {
            return tokens.joined()
        }

        var result = tokens.joined(separator: " ")

        result = result.replacingOccurrences(
            of: #" +([,.!?;:%)\]])"#,
            with: "$1",
            options: .regularExpression
        )

        result = result.replacingOccurrences(
            of: #"([¿¡(\[]) +"#,
            with: "$1",
            options: .regularExpression
        )

        return result
    }

    // MARK: - 生成回复

    func generate(
        seed: [String]? = nil,
        maxLength: Int = 100,
        in lang: BotLanguage? = nil
    ) -> String {

        let target = lang ?? (
            language == .auto
                ? detectedLanguage
                : language
        )

        guard let chain = chains[target] else {
            return ""
        }

        var state = seed
            ?? Array(repeating: start, count: order)

        var result = state.filter {
            $0 != start && $0 != end
        }

        for _ in 0..<maxLength {

            guard let options = chain[state] else {
                break
            }

            let next = sample(options)

            if next == end {
                break
            }

            result.append(next)

            state = Array(state.dropFirst()) + [next]
        }

        return format(result, language: target)
    }

    // MARK: - 聊天

    func reply(to input: String) -> String {

        let target = language == .auto
            ? detectLanguage(input)
            : language

        detectedLanguage = target

        guard let chain = chains[target] else {
            return "No language model available."
        }

        let keywords = Set(
            tokenize(input, language: target)
                .filter {
                    $0.contains {
                        $0.isLetter || $0.isNumber
                    }
                }
                .map { $0.lowercased() }
        )

        var bestScore = 0
        var candidates: [[String]] = []

        for state in chain.keys {

            let words = Set(
                state.map { $0.lowercased() }
            )

            let score = keywords
                .intersection(words)
                .count

            if score > bestScore {

                bestScore = score
                candidates = [state]

            } else if score == bestScore && score > 0 {

                candidates.append(state)
            }
        }

        let response = generate(
            seed: candidates.randomElement(),
            in: target
        )

        if !response.isEmpty {
            return response
        }

        return generate(in: target)
    }

    // MARK: - 多语言学习

    func learn(_ text: String) {

        let lines = text
            .components(separatedBy: .newlines)
            .map {
                $0.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
            }
            .filter { !$0.isEmpty }

        for line in lines {

            let lang = language == .auto
                ? detectLanguage(line)
                : language

            languageCorpora[lang, default: []].append(line)
        }

        save()
        rebuild()
    }

    // MARK: - 保存语料

    private func save() {

        if let data = try? JSONEncoder().encode(
            languageCorpora
        ) {
            UserDefaults.standard.set(
                data,
                forKey: storageKey
            )
        }
    }

    // MARK: - 重置模型

    func reset() {
        languageCorpora = defaultCorpus
        save()
        rebuild()
    }
}
