import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ContentView: View {
    private let minPlayers = 2
    private let maxPlayers = 8

    @State private var playerCount = 2
    @State private var playerNames = Array(repeating: "", count: 8)
    @State private var playerInputs = Array(repeating: "", count: 8)
    @State private var tableInput = ""
    @State private var output = ""
    @State private var playerSummaries: [String] = []

    private typealias Hand = (Int32, Int32, Int32, Int32, Int32, Int32)
    private typealias PlayerCards = (CChar, CChar, CChar, CChar)

    private var playerCountBinding: Binding<Int> {
        Binding(
            get: { playerCount },
            set: { playerCount = min(max($0, minPlayers), maxPlayers) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("Players (\(minPlayers)-\(maxPlayers))")
                    TextField("\(minPlayers)-\(maxPlayers)", value: playerCountBinding, format: .number)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    Stepper("Players", value: playerCountBinding, in: minPlayers...maxPlayers)
                        .labelsHidden()
                }

                VStack(spacing: 8) {
                    ForEach(0..<playerCount, id: \.self) { index in
                        HStack {
                            TextField("Player \(index + 1)", text: $playerNames[index])
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .frame(width: 110)
                            CardTextField(
                                placeholder: "e.g. Ah Kd",
                                text: $playerInputs[index],
                                maxCards: 2,
                                usedCards: usedCards(excludingPlayer: index)
                            )
                        }
                    }

                    HStack {
                        Text("Table")
                            .frame(width: 110, alignment: .leading)
                        CardTextField(
                            placeholder: "e.g. 2c 7d Ts Jh Qc",
                            text: $tableInput,
                            maxCards: 5,
                            usedCards: usedCards(excludingTable: true)
                        )
                    }
                }

                Button("Run") {
                    evaluateWinner()
                }

                Text(output)
                    .font(.headline)

                if !playerSummaries.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(playerSummaries.enumerated()), id: \.offset) { _, summary in
                            Text(summary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
    }

    private func evaluateWinner() {
        var seenCards = Set<String>()
        var playersCards: [PlayerCards] = []

        for index in 0..<playerCount {
            switch parseCards(playerInputs[index], expectedCount: 2, label: displayName(for: index), seenCards: &seenCards) {
            case .success(let cards):
                playersCards.append((cards[0], cards[1], cards[2], cards[3]))
            case .failure(let error):
                playerSummaries = []
                output = error.message
                return
            }
        }

        var tableCards: [CChar]
        switch parseCards(tableInput, expectedCount: 5, label: "Table", seenCards: &seenCards) {
        case .success(let cards):
            tableCards = cards
        case .failure(let error):
            playerSummaries = []
            output = error.message
            return
        }

        let isValid = playersCards.withUnsafeMutableBufferPointer { playersBuffer in
            tableCards.withUnsafeMutableBufferPointer { tableBuffer in
                verify_cards(Int32(playersBuffer.count), playersBuffer.baseAddress, tableBuffer.baseAddress)
            }
        }

        guard isValid else {
            playerSummaries = []
            output = "Invalid or duplicate cards"
            return
        }

        var hands: [Hand] = Array(repeating: (-1, -1, -1, -1, -1, -1), count: playerCount)
        let winner = tableCards.withUnsafeMutableBufferPointer { tableBuffer -> Int32 in
            for i in 0..<playersCards.count {
                withUnsafeMutablePointer(to: &playersCards[i]) { playerPtr in
                    playerPtr.withMemoryRebound(to: CChar.self, capacity: 4) { playerChars in
                        withUnsafeMutablePointer(to: &hands[i]) { handPtr in
                            handPtr.withMemoryRebound(to: Int32.self, capacity: 6) { handInts in
                                get_hand(playerChars, tableBuffer.baseAddress, handInts)
                            }
                        }
                    }
                }
            }

            return hands.withUnsafeMutableBufferPointer { handsBuffer in
                get_winner(Int32(handsBuffer.count), handsBuffer.baseAddress)
            }
        }

        playerSummaries = (0..<hands.count).map { i in
            let name = displayName(for: i)
            //let holeCards = formatPlayerCards(playersCards[i])
            let handDescription = formatHand(hands[i])
            return "\(name): \(handDescription)"
        }
        output = winner == 0 ? "Draw" : "\(displayName(for: Int(winner) - 1)) wins"
    }

    private func displayName(for index: Int) -> String {
        let trimmed = playerNames[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Player \(index + 1)" : trimmed
    }

    private func usedCards(excludingPlayer excludedIndex: Int? = nil, excludingTable: Bool = false) -> Set<String> {
        var cards = Set<String>()
        for index in 0..<playerCount where index != excludedIndex {
            cards.formUnion(CardInputHelper.completedCards(in: playerInputs[index]))
        }
        if !excludingTable {
            cards.formUnion(CardInputHelper.completedCards(in: tableInput))
        }
        return cards
    }

    private func formatPlayerCards(_ cards: PlayerCards) -> String {
        let chars = [cards.0, cards.1, cards.2, cards.3].map { Character(UnicodeScalar(UInt8(bitPattern: $0))) }
        return "\(chars[0])\(chars[1]) \(chars[2])\(chars[3])"
    }

    private func formatHand(_ hand: Hand) -> String {
        let combo = comboName(hand.0)
        let cards = [hand.1, hand.2, hand.3, hand.4, hand.5]
            .map(cardValueName)
            .joined(separator: " ")
        return "\(combo) (\(cards))"
    }

    private func comboName(_ combo: Int32) -> String {
        switch combo {
        case 0: return "High Card"
        case 1: return "Pair"
        case 2: return "Two Pair"
        case 3: return "Three of a Kind"
        case 4: return "Straight"
        case 5: return "Flush"
        case 6: return "Full House"
        case 7: return "Poker"
        case 8: return "Straight Flush"
        default: return "Unknown"
        }
    }

    private func cardValueName(_ value: Int32) -> String {
        let normalized = ((Int(value) % 13) + 13) % 13
        switch normalized {
        case 0: return "K"
        case 1: return "A"
        case 2...9: return String(normalized)
        case 10: return "T"
        case 11: return "J"
        case 12: return "Q"
        default: return "?"
        }
    }

    private struct CardParseError: Error {
        let message: String
    }

    private static let validValues: Set<Character> = Set("23456789TJQKA")
    private static let validSuits: Set<Character> = Set("hscd")

    private func parseCards(
        _ input: String,
        expectedCount: Int,
        label: String,
        seenCards: inout Set<String>
    ) -> Result<[CChar], CardParseError> {
        let tokens = input.split(whereSeparator: \.isWhitespace)
        guard tokens.count == expectedCount else {
            let example = expectedCount == 2 ? "Ah Kd" : "2c 7d Ts Jh Qc"
            return .failure(CardParseError(message: "\(label): expected \(expectedCount) cards (e.g. \"\(example)\")"))
        }

        var result: [CChar] = []
        result.reserveCapacity(expectedCount * 2)

        for token in tokens {
            guard token.count == 2,
                  let valueChar = token.first,
                  let suitChar = token.last,
                  Self.validValues.contains(valueChar),
                  Self.validSuits.contains(suitChar),
                  let valueASCII = valueChar.asciiValue,
                  let suitASCII = suitChar.asciiValue else {
                return .failure(CardParseError(message: "\(label): invalid card \"\(token)\""))
            }

            let cardKey = String(token)
            guard seenCards.insert(cardKey).inserted else {
                return .failure(CardParseError(message: "Duplicate card \"\(cardKey)\""))
            }

            result.append(CChar(bitPattern: valueASCII))
            result.append(CChar(bitPattern: suitASCII))
        }

        return .success(result)
    }
}

enum CardInputMode: Equatable {
    case value
    case suit(value: Character)
    case complete
}

enum CardInputHelper {
    static let valueRows: [[Character]] = [
        Array("23456"),
        Array("789TJ"),
        Array("QKA"),
    ]

    static let suits: [(code: Character, symbol: String, isRed: Bool)] = [
        ("h", "♥", true),
        ("d", "♦", true),
        ("s", "♠", false),
        ("c", "♣", false),
    ]

    static func mode(for text: String, maxCards: Int) -> CardInputMode {
        let tokens = text.split(whereSeparator: \.isWhitespace)
        if tokens.isEmpty {
            return .value
        }

        let endsWithWhitespace = text.last?.isWhitespace == true
        if !endsWithWhitespace, let last = tokens.last, last.count == 1, let value = last.first {
            return .suit(value: value)
        }

        if tokens.count >= maxCards {
            return .complete
        }

        return .value
    }

    static func completedCards(in text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace)
            .filter { $0.count == 2 }
            .map(String.init)
    }

    static func completedCount(for text: String) -> Int {
        completedCards(in: text).count
    }

    static func appendValue(_ value: Character, to text: String, maxCards: Int) -> String {
        guard case .value = mode(for: text, maxCards: maxCards) else {
            return text
        }
        var updated = text
        if let last = updated.last, !last.isWhitespace {
            updated.append(" ")
        }
        updated.append(value)
        return updated
    }

    static func appendSuit(
        _ suit: Character,
        to text: String,
        maxCards: Int,
        usedCards: Set<String> = []
    ) -> String {
        guard case .suit(let value) = mode(for: text, maxCards: maxCards) else {
            return text
        }
        guard !usedCards.contains("\(value)\(suit)") else {
            return text
        }
        var updated = text
        updated.append(suit)
        if completedCount(for: updated) < maxCards {
            updated.append(" ")
        }
        return updated
    }

    static func backspace(from text: String) -> String {
        var updated = text
        while let last = updated.last, last.isWhitespace {
            updated.removeLast()
        }
        if !updated.isEmpty {
            updated.removeLast()
        }
        return updated
    }
}

#if os(iOS)
struct CardTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    let maxCards: Int
    let usedCards: Set<String>

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.placeholder = placeholder
        textField.borderStyle = .roundedRect
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .none
        textField.spellCheckingType = .no
        textField.clearButtonMode = .always
        textField.delegate = context.coordinator
        textField.inputAssistantItem.leadingBarButtonGroups = []
        textField.inputAssistantItem.trailingBarButtonGroups = []
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.setContentHuggingPriority(.defaultHigh, for: .vertical)

        let inputView = UIInputView(frame: CGRect(x: 0, y: 0, width: 0, height: 248), inputViewStyle: .keyboard)
        inputView.allowsSelfSizing = true

        let hostingController = context.coordinator.makeHostingController(for: textField)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        hostingController.view.backgroundColor = .clear
        inputView.addSubview(hostingController.view)

        NSLayoutConstraint.activate([
            hostingController.view.leadingAnchor.constraint(equalTo: inputView.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: inputView.trailingAnchor),
            hostingController.view.topAnchor.constraint(equalTo: inputView.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: inputView.safeAreaLayoutGuide.bottomAnchor),
            hostingController.view.heightAnchor.constraint(equalToConstant: 248),
        ])

        textField.inputView = inputView
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        uiView.placeholder = placeholder
        if uiView.text != text {
            uiView.text = text
            context.coordinator.moveCursorToEnd(of: uiView)
        }
        context.coordinator.syncKeyboard(for: text, textField: uiView)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let height = uiView.intrinsicContentSize.height
        let width = proposal.width ?? uiView.intrinsicContentSize.width
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: CardTextField
        private var hostingController: UIHostingController<CardKeyboardView>?

        init(_ parent: CardTextField) {
            self.parent = parent
        }

        fileprivate func makeHostingController(for textField: UITextField) -> UIHostingController<CardKeyboardView> {
            let controller = UIHostingController(rootView: makeKeyboardView(for: parent.text, textField: textField))
            self.hostingController = controller
            return controller
        }

        func syncKeyboard(for text: String, textField: UITextField) {
            hostingController?.rootView = makeKeyboardView(for: text, textField: textField)
        }

        private func effectiveUsedCards(for currentText: String) -> Set<String> {
            parent.usedCards.union(CardInputHelper.completedCards(in: currentText))
        }

        private func makeKeyboardView(for currentText: String, textField: UITextField) -> CardKeyboardView {
            CardKeyboardView(
                text: currentText,
                maxCards: parent.maxCards,
                usedCards: effectiveUsedCards(for: currentText),
                onSelectValue: { [weak self, weak textField] value in
                    guard let self, let textField else { return }
                    let current = textField.text ?? ""
                    let updated = CardInputHelper.appendValue(value, to: current, maxCards: self.parent.maxCards)
                    self.applyUpdate(updated, to: textField)
                },
                onSelectSuit: { [weak self, weak textField] suit in
                    guard let self, let textField else { return }
                    let current = textField.text ?? ""
                    let updated = CardInputHelper.appendSuit(
                        suit,
                        to: current,
                        maxCards: self.parent.maxCards,
                        usedCards: self.effectiveUsedCards(for: current)
                    )
                    self.applyUpdate(updated, to: textField)
                },
                onBackspace: { [weak self, weak textField] in
                    guard let self, let textField else { return }
                    let current = textField.text ?? ""
                    let updated = CardInputHelper.backspace(from: current)
                    self.applyUpdate(updated, to: textField)
                },
                onClear: { [weak self, weak textField] in
                    guard let self, let textField else { return }
                    self.applyUpdate("", to: textField)
                },
                onDone: { [weak textField] in
                    textField?.resignFirstResponder()
                }
            )
        }

        private func applyUpdate(_ updated: String, to textField: UITextField) {
            textField.text = updated
            parent.text = updated
            moveCursorToEnd(of: textField)
            syncKeyboard(for: updated, textField: textField)
        }

        func moveCursorToEnd(of textField: UITextField) {
            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            moveCursorToEnd(of: textField)
            syncKeyboard(for: textField.text ?? "", textField: textField)
        }

        func textFieldShouldClear(_ textField: UITextField) -> Bool {
            applyUpdate("", to: textField)
            return false
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            false
        }
    }
}

private struct CardKeyboardView: View {
    let text: String
    let maxCards: Int
    let usedCards: Set<String>
    let onSelectValue: (Character) -> Void
    let onSelectSuit: (Character) -> Void
    let onBackspace: () -> Void
    let onClear: () -> Void
    let onDone: () -> Void

    private var mode: CardInputMode {
        CardInputHelper.mode(for: text, maxCards: maxCards)
    }

    private var completedCount: Int {
        CardInputHelper.completedCount(for: text)
    }

    private var statusTitle: String {
        switch mode {
        case .value:
            return "Value (\(completedCount + 1)/\(maxCards))"
        case .suit(let value):
            return "Suit for \(value) (\(completedCount + 1)/\(maxCards))"
        case .complete:
            return "Complete (\(maxCards)/\(maxCards))"
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(statusTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Clear", action: onClear)
                    .font(.subheadline)
                    .disabled(text.isEmpty)
                Button("Done", action: onDone)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 4)

            switch mode {
            case .value:
                valuePad
            case .suit(let value):
                suitPad(for: value)
            case .complete:
                completePad
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var valuePad: some View {
        VStack(spacing: 8) {
            ForEach(Array(CardInputHelper.valueRows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { value in
                        keyButton {
                            Text(String(value))
                                .font(.title2.weight(.medium))
                        } action: {
                            onSelectValue(value)
                        }
                    }

                    if rowIndex == CardInputHelper.valueRows.count - 1 {
                        backspaceButton
                    }
                }
            }
        }
    }

    private func suitPad(for value: Character) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                suitButton(CardInputHelper.suits[0], for: value)
                suitButton(CardInputHelper.suits[1], for: value)
            }
            HStack(spacing: 8) {
                suitButton(CardInputHelper.suits[2], for: value)
                suitButton(CardInputHelper.suits[3], for: value)
            }
            backspaceButton
                .frame(height: 44)
        }
    }

    private var completePad: some View {
        VStack(spacing: 12) {
            Spacer()
            Label("All \(maxCards) cards entered", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(.green)
            backspaceButton
                .frame(maxWidth: 160, maxHeight: 48)
            Spacer()
        }
    }

    private func suitButton(_ suit: (code: Character, symbol: String, isRed: Bool), for value: Character) -> some View {
        let isUsed = usedCards.contains("\(value)\(suit.code)")
        return Button {
            onSelectSuit(suit.code)
        } label: {
            HStack(spacing: 6) {
                Text(suit.symbol)
                    .font(.title)
                Text(String(suit.code))
                    .font(.title3.weight(.medium))
            }
            .foregroundStyle(isUsed ? Color.secondary.opacity(0.45) : (suit.isRed ? Color.red : Color.primary))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                Color(uiColor: isUsed ? .secondarySystemBackground : .systemBackground),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .shadow(color: isUsed ? .clear : .black.opacity(0.18), radius: 0, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .disabled(isUsed)
    }

    private var backspaceButton: some View {
        Button(action: onBackspace) {
            Image(systemName: "delete.left")
                .font(.title3.weight(.medium))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(text.isEmpty)
    }

    private func keyButton<Label: View>(
        @ViewBuilder label: () -> Label,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 8))
                .shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }
}
#else
struct CardTextField: View {
    let placeholder: String
    @Binding var text: String
    let maxCards: Int
    let usedCards: Set<String>

    var body: some View {
        HStack(spacing: 4) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
#endif
