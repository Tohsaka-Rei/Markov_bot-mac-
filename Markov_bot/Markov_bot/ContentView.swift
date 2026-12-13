//
//  ContentView.swift
//  Markov_bot
//
//  Created by Wilhelm Friedrich on 12/9/26.
//


import SwiftUI

// 聊天消息数据结构
struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let date = Date()
}

struct ContentView: View {

    @StateObject private var engine = MarkovEngine()

    @State private var input = ""
    @State private var learningText = ""
    @State private var showLearning = false
    @State private var showReset = false

    @State private var messages: [ChatMessage] = [
        ChatMessage(
            text: "你好！我是 Markov Bot，一个基于马尔可夫链的本地聊天机器人。",
            isUser: false
        )
    ]

    var body: some View {

        HStack(spacing: 0) {

            ScrollView {
                sidebar
            }
            .frame(width: 250)

            Divider()

            VStack(spacing: 0) {

                header

                Divider()

                chatArea

                Divider()

                inputArea
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .sheet(isPresented: $showLearning) {
            learningView
        }
        .alert(
            "恢复默认语料？",
            isPresented: $showReset
        ) {
            Button("取消", role: .cancel) {}

            Button("恢复", role: .destructive) {
                engine.reset()
            }
        } message: {
            Text("之前学习的自定义语料将被删除。")
        }
    }

    // MARK: - 侧边栏

    private var sidebar: some View {

        VStack(alignment: .leading, spacing: 18) {

            Image(systemName: "brain.head.profile")
                .font(.system(size: 42))
                .foregroundStyle(.blue)

            Text("Markov Bot")
                .font(.title2.bold())

            Text("本地概率语言模型")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            Text("模型设置")
                .font(.headline)
            Picker("回复语言", selection: $engine.language) {
                ForEach(BotLanguage.allCases) { lang in
                    Text(lang.name)
                        .tag(lang)
                }
            }
            .pickerStyle(.menu)

            Text("当前语言：")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(engine.detectedLanguage.name)
                .font(.system(size: 13))

            Picker(
                "模型阶数",
                selection: Binding(
                    get: { engine.order },
                    set: { engine.setOrder($0) }
                )
            ) {
                ForEach(1...5, id: \.self) { value in
                    Text("\(value) 阶")
                        .tag(value)
                }
            }

            Divider()

            Text("模型状态")
                .font(.headline)

            HStack {
                Circle()
                    .fill(.green)
                    .frame(width: 8, height: 8)

                Text("训练完成")
                    .font(.caption)
            }

            Text("状态数：\(engine.stateCount)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("语料数：\(engine.corpus.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider()

            Text("语言模型")
                .font(.headline)

            ForEach(
                BotLanguage.allCases.filter { $0 != .auto }
            ) { lang in

                HStack {
                    Text(lang.name)
                        .font(.caption)

                    Spacer()

                    Text("\(engine.corpusCount(for: lang))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Button {
                showLearning = true
            } label: {
                Label("学习语料", systemImage: "book")
            }

            Button {
                messages.removeAll()
            } label: {
                Label("清空对话", systemImage: "trash")
            }

            Button {
                showReset = true
            } label: {
                Label(
                    "重置模型",
                    systemImage: "arrow.counterclockwise"
                )
            }

            Spacer()

            Label(
                "离线运行",
                systemImage: "checkmark.shield"
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            Text("Version 1.0")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial)
        .buttonStyle(.borderless)
    }

    // MARK: - 顶部标题

    private var header: some View {

        HStack(spacing: 12) {

            Image(systemName: "brain.head.profile")
                .font(.title2)
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 4) {

                Text("Markov Bot")
                    .font(.headline)

                Text(
                    "Order \(engine.order) · \(engine.detectedLanguage.name)"
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.green)

            Text("Online")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
    }

    // MARK: - 聊天区域

    private var chatArea: some View {

        ScrollViewReader { proxy in

            ScrollView {

                LazyVStack(spacing: 18) {

                    ForEach(messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }
                }
                .padding(20)
            }
            .onChange(of: messages.count) { _ in

                if let last = messages.last {
                    withAnimation {
                        proxy.scrollTo(
                            last.id,
                            anchor: .bottom
                        )
                    }
                }
            }
        }
    }

    // MARK: - 消息气泡

    private func messageBubble(
        _ message: ChatMessage
    ) -> some View {

        HStack(alignment: .top, spacing: 10) {

            if message.isUser {
                Spacer(minLength: 60)
            }

            if !message.isUser {

                Image(systemName: "brain.head.profile")
                    .font(.system(size: 18))
                    .foregroundStyle(.blue)
                    .frame(width: 34, height: 34)
                    .background(
                        Color.blue.opacity(0.12)
                    )
                    .clipShape(Circle())
            }

            VStack(
                alignment: message.isUser
                    ? .trailing : .leading,
                spacing: 5
            ) {

                Text(message.text)
                    .font(.system(size: 14))
                    .textSelection(.enabled)
                    .padding(12)
                    .foregroundStyle(
                        message.isUser
                            ? Color.white
                            : Color.primary
                    )
                    .background(
                        message.isUser
                            ? Color.blue
                            : Color.gray.opacity(0.14)
                    )
                    .clipShape(
                        RoundedRectangle(cornerRadius: 16)
                    )

                Text(message.date, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !message.isUser {
                Spacer(minLength: 60)
            }
        }
    }

    // MARK: - 输入区域

    private var inputArea: some View {

        VStack(spacing: 8) {

            HStack(spacing: 12) {

                TextField(
                    "输入消息...",
                    text: $input
                )
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .padding(12)
                .background(
                    Color.gray.opacity(0.10)
                )
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )
                .onSubmit {
                    sendMessage()
                }

                Button {
                    sendMessage()
                } label: {

                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(
                            input.trimmingCharacters(
                                in: .whitespacesAndNewlines
                            ).isEmpty
                                ? Color.gray
                                : Color.blue
                        )
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )
                }
                .buttonStyle(.plain)
                .disabled(
                    input.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                )
            }

            Text("Markov Chain · Swift · Offline")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
    }

    // MARK: - 发送消息

    private func sendMessage() {

        let text = input.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !text.isEmpty else {
            return
        }

        messages.append(
            ChatMessage(
                text: text,
                isUser: true
            )
        )

        input = ""

        let response = engine.reply(to: text)

        messages.append(
            ChatMessage(
                text: response,
                isUser: false
            )
        )
    }

    // MARK: - 语料学习窗口

    private var learningView: some View {

        VStack(alignment: .leading, spacing: 16) {

            Label(
                "训练马尔可夫链",
                systemImage: "brain.head.profile"
            )
            .font(.title2.bold())

            Text("输入新的训练语料，每行一句。")
                .foregroundStyle(.secondary)

            TextEditor(text: $learningText)
                .font(.system(size: 14))
                .padding(8)
                .border(Color.gray.opacity(0.3))
                .frame(minHeight: 220)

            HStack {

                Text("字符数：\(learningText.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button("取消") {
                    showLearning = false
                }

                Button("开始训练") {

                    engine.learn(learningText)

                    learningText = ""
                    showLearning = false

                    messages.append(
                        ChatMessage(
                            text: "新的语料已经学习完成！",
                            isUser: false
                        )
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    learningText.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                )
            }
        }
        .padding(24)
        .frame(width: 500, height: 380)
    }
}

#Preview {
    ContentView()
}

