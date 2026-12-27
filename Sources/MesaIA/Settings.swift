import Foundation
import MesaLayout

private var usesSpanish: Bool { Locale.preferredLanguages.first?.hasPrefix("es") == true }

func text(_ english: String, _ spanish: String) -> String {
    usesSpanish ? spanish : english
}

enum WindowCommand {
    case arrange, undo

    func title(spanish: Bool = usesSpanish) -> String {
        switch self {
        case .arrange: spanish ? "Organizar ventanas" : "Arrange windows"
        case .undo: spanish ? "Deshacer la última disposición" : "Undo last layout"
        }
    }
}

// A successful new arrangement replaces the only undo snapshot. Always name the interrupted command.
func accessibilityHint(for command: WindowCommand?, detailed: Bool, spanish: Bool = usesSpanish) -> String {
    let instruction: String
    if detailed {
        instruction =
            spanish
            ? "Abre Privacidad y seguridad, elige Accesibilidad y activa Mesa IA."
            : "Open Privacy & Security, select Accessibility and enable Mesa IA."
    } else {
        instruction = spanish ? "Activa Accesibilidad para Mesa IA." : "Enable Accessibility for Mesa IA."
    }
    guard let command else { return instruction }
    let title = command.title(spanish: spanish)
    return instruction + (spanish ? " Después elige «\(title)»." : " Then choose “\(title)”.")
}

struct WindowSlot: Codable {
    let name: String
    let bundle: String
    var weight = 1
    var minimum = 0

    var valid: Bool {
        !name.isEmpty && name.count <= 256 && !bundle.isEmpty && bundle.count <= 256
            && (1...4).contains(weight) && (0...4096).contains(minimum)
    }
}

struct Settings: Codable {
    private static let key = "workspace.v1"
    static let defaults = [
        WindowSlot(name: "ChatGPT", bundle: "com.openai.codex"),
        WindowSlot(name: "Claude", bundle: "com.anthropic.claudefordesktop"),
        WindowSlot(name: "Gemini", bundle: "com.google.GeminiMacOS"),
    ]
    var slots = defaults
    var axis = Axis.columns
    var gap = 8
    var inset = 0
    var includeConcealed = false
    var launchMissing = false
    var hotkey = false

    enum Destination: String, Codable, CaseIterable {
        case automatic, primary, pointer

        var label: String {
            switch self {
            case .automatic: text("Second display if available", "Segunda pantalla si está disponible")
            case .primary: text("Primary display", "Pantalla principal")
            case .pointer: text("Display under pointer", "Pantalla bajo el puntero")
            }
        }

        var choice: ScreenChoice {
            switch self {
            case .automatic: .automatic
            case .primary: .primary
            case .pointer: .pointer
            }
        }
    }
    var display = Destination.automatic

    func plan(for area: Frame) -> Layout {
        Layout(
            area: area, axis: axis, gap: gap, inset: inset,
            tiles: slots.map { Tile(weight: $0.weight, minimum: $0.minimum) })
    }

    static func load() -> Settings {
        guard let data = UserDefaults.standard.data(forKey: key),
            let prefs = try? JSONDecoder().decode(Self.self, from: data),
            (1...8).contains(prefs.slots.count), prefs.slots.allSatisfy(\.valid),
            (0...64).contains(prefs.gap), (0...64).contains(prefs.inset)
        else { return Self() }
        return prefs
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
