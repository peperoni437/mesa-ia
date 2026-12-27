#if STANDALONE
    @main
    struct TestRunner {
        @MainActor static func main() async throws {
            try knownLayouts()
            try malformedInput()
            try selectionRules()
            try generatedLayouts()
            print("Passed layout, input and selection checks, including 64,000 generated layouts.")
            try await arrangementChecks()
            print("Passed arrangement, failure recovery and undo checks with simulated windows.")
        }
    }
#else
    import Testing

    @Test func standardExamples() throws { try knownLayouts() }
    @Test func invalidLayouts() throws { try malformedInput() }
    @Test func windowAndScreenPriority() throws { try selectionRules() }
    @Test func generatedCases() throws { try generatedLayouts() }
    @Test @MainActor func arrangementLifecycle() async throws { try await arrangementChecks() }
#endif
