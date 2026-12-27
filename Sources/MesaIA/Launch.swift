import AppKit
@preconcurrency import ApplicationServices
import MesaLayout

@main
struct Launch {
    @MainActor static func main() {
        let app = NSApplication.shared
        let controller = Controller()
        app.setActivationPolicy(.accessory)
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }
}

@MainActor
final class Controller: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem?
    private var busy = false
    private var operation: Task<Void, Never>?
    private var prompted = false
    private var summary = text("Ready", "Preparada")
    private let shortcut = Shortcut()
    private var previous: Arrangement?
    var settings = Settings.load()
    var pinned: UInt32?

    var target: Display? {
        Display.selected(pinned.map(ScreenChoice.pinned) ?? settings.display.choice)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "Mesa IA") {
            image.isTemplate = true
            icon.button?.image = image
        } else {
            icon.button?.title = "IA"
        }
        item = icon
        if settings.hotkey && !shortcut.enable() {
            summary = text("Shortcut unavailable", "Atajo no disponible")
        }
        refresh()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { refresh() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !busy { item?.button?.performClick(nil) }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { shortcut.disable() }

    func refresh() {
        item?.button?.toolTip = "Mesa IA · " + summary
        item?.menu = makeMenu(
            status: summary, busy: busy, cancellable: operation?.isCancelled == false, undo: previous != nil,
            hotkey: shortcut.active)
    }

    func update(_ change: (inout Settings) -> Void) {
        change(&settings)
        settings.save()
        summary = text("Ready", "Preparada")
        refresh()
    }

    func toggleShortcut() {
        if shortcut.active || settings.hotkey {
            shortcut.disable()
            update { $0.hotkey = false }
        } else if shortcut.enable() {
            update { $0.hotkey = true }
        } else {
            alert(
                text("Shortcut unavailable", "Atajo no disponible"),
                text(
                    "Use Arrange from the menu, or free ⌃⌥⌘3 in other apps.",
                    "Usa Organizar en el menú o libera ⌃⌥⌘3 en otras apps."))
        }
    }

    func askForAccessibility(for command: WindowCommand? = nil) {
        summary = accessibilityHint(for: command, detailed: false)
        refresh()
        guard !prompted else {
            alert(
                text("Grant Accessibility in System Settings", "Activa Accesibilidad en Ajustes del Sistema"),
                accessibilityHint(for: command, detailed: true))
            return
        }
        prompted = true
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    func chooseApplication(replacing index: Int?) {
        guard !busy else { return }
        busy = true
        defer {
            busy = false
            refresh()
        }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        picker.canChooseFiles = true
        picker.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        picker.message = text(
            "Choose an app for this window. Repeat an app for multiple windows.",
            "Elige la app para esta ventana. Repite una app si quieres varias ventanas.")
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        guard let id = Bundle(url: url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier else {
            alert("Mesa IA", text("Choose another application.", "Elige otra aplicación."))
            return
        }
        var slot = WindowSlot(name: url.deletingPathExtension().lastPathComponent, bundle: id)
        guard slot.valid else {
            alert(
                "Mesa IA",
                text("The app name or identifier is invalid.", "El nombre o identificador no es válido."))
            return
        }
        if let index {
            slot.weight = settings.slots[index].weight
            slot.minimum = settings.slots[index].minimum
            update { $0.slots[index] = slot }
        } else if settings.slots.count < 8 {
            update { $0.slots.append(slot) }
        }
    }

    func preview() {
        guard !busy else { return }
        busy = true
        defer {
            busy = false
            refresh()
        }
        do {
            guard let display = target else { throw AppError.display }
            let plan = settings.plan(for: display.area)
            let frames = try plan.frames()
            let detail = frames.enumerated().map { index, frame in
                "\(index + 1)    \(settings.slots[index].name)     \(frame.width) × \(frame.height) pt"
            }.joined(separator: "\n")
            let note = text(
                "Actual sizes may change to fit app limits.",
                "Las medidas pueden variar según los límites de cada app.")
            alert(display.label, detail + "\n\n" + note, drawing: Preview(area: display.area, frames: frames))
            summary = text("Preview ready", "Vista previa lista")
        } catch {
            explain(error, status: text("Could not preview layout", "No se pudo mostrar la vista previa"))
        }
    }

    func exportPlan() {
        guard !busy else { return }
        busy = true
        defer {
            busy = false
            refresh()
        }
        do {
            guard let display = target else { throw AppError.display }
            let plan = settings.plan(for: display.area)
            _ = try plan.frames()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(plan)
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "mesa-layout.json"
            panel.allowedContentTypes = [.json]
            panel.message = text(
                "Save this layout for mesa-plan. Contains geometry only.",
                "Guarda esta disposición para mesa-plan. Contiene solo medidas.")
            NSApp.activate()
            if panel.runModal() == .OK, let url = panel.url {
                try data.write(to: url, options: .atomic)
                summary = text("Layout exported", "Disposición exportada")
            }
        } catch {
            explain(error, status: text("Could not export layout", "No se pudo exportar la disposición"))
        }
    }

    private func alert(_ title: String, _ detail: String, drawing: NSView? = nil) {
        let box = NSAlert()
        box.messageText = title
        box.informativeText = detail
        box.accessoryView = drawing
        box.addButton(withTitle: text("OK", "Aceptar"))
        NSApp.activate()
        _ = box.runModal()
    }

    private func explain(_ error: Error, status: String = text("Could not arrange", "No se pudo organizar")) {
        var detail: String
        let failure = error as? ArrangementFailure
        let cause = failure?.reason ?? error
        switch cause {
        case is CancellationError:
            summary = text("Cancelled", "Cancelada")
            if let failure, !failure.unrestored.isEmpty {
                alert("Mesa IA", undoWarning(failure.unrestored))
            }
            return
        case AppError.display, ArrangementError.displayChanged:
            detail = text(
                "The display changed. Select a connected display and try again.",
                "Ha cambiado la pantalla. Selecciona una conectada y vuelve a intentarlo.")
        case LayoutError.insufficientSpace(let required, let available):
            detail = text(
                "The windows need at least \(required) pt. Only \(available) pt are available. Try fewer windows, smaller gaps or the other direction.",
                "Las ventanas necesitan al menos \(required) pt. Hay \(available) pt disponibles. Prueba con menos ventanas, menos separación u otra orientación."
            )
        case is LayoutError:
            detail = text("Check spacing and minimum sizes.", "Revisa los márgenes y tamaños mínimos.")
        case ArrangementError.notVisible:
            detail = text(
                "Make sure the windows share the same desktop. Check Stage Manager and full-screen mode.",
                "Pon las ventanas en el mismo escritorio. Comprueba el Organizador Visual y el modo de pantalla completa."
            )
        case is ArrangementError:
            detail = text(
                "A window did not fit. Try fewer windows or a larger screen.",
                "Una ventana no encaja. Prueba con menos ventanas o una pantalla más grande.")
        default:
            detail = cause.localizedDescription
        }
        if let failure, !failure.unrestored.isEmpty {
            detail += "\n\n" + undoWarning(failure.unrestored)
        }
        summary = status
        alert("Mesa IA", detail)
    }

    private func undoWarning(_ indices: [Int]) -> String {
        let numbers = indices.map { String($0 + 1) }.joined(separator: ", ")
        return text(
            "Check these windows manually. Their original state could not be verified (\(numbers)).",
            "Revisa estas ventanas a mano. No se pudo comprobar su estado original (\(numbers)).")
    }

    func cancel() {
        operation?.cancel()
        summary = text("Stopping…", "Deteniendo…")
        refresh()
    }

    func arrange() {
        guard !busy else { return }
        guard let display = target else {
            explain(AppError.display)
            refresh()
            return
        }
        guard AXIsProcessTrusted() else {
            askForAccessibility(for: .arrange)
            return
        }
        busy = true
        summary = text("Arranging…", "Organizando…")
        operation = Task { @MainActor in
            defer {
                operation = nil
                busy = false
                refresh()
            }
            do {
                // Let the menu close before querying the frontmost window.
                try await Task.sleep(for: .milliseconds(130))
                let plan = settings.plan(for: display.area)
                _ = try plan.frames()
                let windows = try await collect(settings: settings, on: display)
                let result = try await Arrangement.apply(
                    plan, to: windows, displayIsCurrent: { display.current })
                previous = result
                summary = text("Arranged on ", "Organizada en ") + display.name
            } catch { explain(error) }
        }
        refresh()
    }

    func undo() {
        guard !busy, let snapshot = previous else { return }
        guard AXIsProcessTrusted() else {
            askForAccessibility(for: .undo)
            return
        }
        busy = true
        summary = text("Restoring…", "Restaurando…")
        refresh()
        Task { @MainActor in
            defer {
                busy = false
                refresh()
            }
            previous = nil
            let failed = await snapshot.undo()
            if failed.isEmpty {
                summary = text("Previous layout restored", "Disposición anterior restaurada")
            } else {
                summary = text("Partially restored", "Restauración parcial")
                alert("Mesa IA", undoWarning(failed))
            }
        }
    }

    private func collect(settings: Settings, on display: Display) async throws -> [NativeWindow] {
        let workspace = NSWorkspace.shared
        var opened = false
        if settings.launchMissing {
            var launched: Set<String> = []
            for slot in settings.slots {
                try Task.checkCancellation()
                guard display.current else { throw AppError.display }
                guard launched.insert(slot.bundle).inserted,
                    NSRunningApplication.runningApplications(withBundleIdentifier: slot.bundle).isEmpty
                else { continue }
                guard let url = workspace.urlForApplication(withBundleIdentifier: slot.bundle) else {
                    throw AppError.message(
                        text(
                            "Choose an installed app in place of \(slot.name).",
                            "Sustituye \(slot.name) por una app instalada."))
                }
                let config = NSWorkspace.OpenConfiguration()
                config.createsNewApplicationInstance = false
                config.activates = false
                _ = try await workspace.openApplication(at: url, configuration: config)
                opened = true
            }
        }

        // Capture every candidate before moving the first one.
        let deadline = ContinuousClock.now.advanced(by: .seconds(opened ? 10 : 0))
        while true {
            guard display.current else { throw AppError.display }
            var windows: [NativeWindow] = []
            var missing: [String] = []
            for slot in settings.slots {
                try Task.checkCancellation()
                if let candidate = NativeWindow.choose(
                    bundle: slot.bundle, screen: display,
                    includeConcealed: settings.includeConcealed, excluding: windows)
                {
                    windows.append(candidate)
                } else {
                    missing.append(slot.name)
                }
            }
            if missing.isEmpty { return windows }
            if ContinuousClock.now >= deadline {
                let names = missing.joined(separator: ", ")
                throw AppError.message(
                    text(
                        "Open a separate, resizable window on this desktop for each missing slot (\(names)). Exit full screen and dismiss dialogs. In Windows you can choose different apps.",
                        "Abre en este escritorio una ventana independiente y ajustable por cada hueco pendiente (\(names)). Sal de pantalla completa y cierra los diálogos. En Ventanas puedes elegir otras apps."
                    ))
            }
            try await Task.sleep(for: .milliseconds(300))
        }
    }
}
