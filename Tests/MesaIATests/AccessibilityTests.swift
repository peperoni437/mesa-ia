#if STANDALONE
    @main
    struct AccessChecks {
        static func main() {
            precondition(correctRetryActions())
            print("Passed English and Spanish Accessibility guidance checks.")
        }
    }
#else
    @testable import MesaIA
    import Testing

    @Test func retryInterruptedCommand() {
        #expect(correctRetryActions())
    }
#endif

// The first request uses the menu status. A later request also shows a detailed alert.
private func correctRetryActions() -> Bool {
    for spanish in [true, false] {
        let arrange = spanish ? "Organizar ventanas" : "Arrange windows"
        let undo = spanish ? "Deshacer la última disposición" : "Undo last layout"
        for detailed in [false, true] {
            let retryUndo = accessibilityHint(for: .undo, detailed: detailed, spanish: spanish)
            let retryArrange = accessibilityHint(for: .arrange, detailed: detailed, spanish: spanish)
            let manual = accessibilityHint(for: nil, detailed: detailed, spanish: spanish)
            guard retryUndo.contains(undo), !retryUndo.contains(arrange),
                retryArrange.contains(arrange), !retryArrange.contains(undo),
                !manual.contains(arrange), !manual.contains(undo)
            else { return false }
        }
    }
    return true
}
