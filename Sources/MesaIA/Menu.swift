import AppKit
import ApplicationServices
import MesaLayout

@MainActor
private final class MenuAction: NSObject {
    private let perform: @MainActor () -> Void
    init(_ perform: @escaping @MainActor () -> Void) { self.perform = perform }
    @objc func run(_ sender: NSMenuItem) { perform() }
}

@MainActor
extension NSMenu {
    fileprivate func command(
        _ title: String, on: Bool = false, enabled: Bool = true, key: String = "",
        _ action: (@MainActor () -> Void)? = nil
    ) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: key)
        if let action {
            let handler = MenuAction(action)
            item.representedObject = handler
            item.target = handler
            item.action = #selector(MenuAction.run(_:))
        }
        item.state = on ? .on : .off
        item.isEnabled = enabled && action != nil
        addItem(item)
    }

    fileprivate func group(_ name: String) -> NSMenu {
        let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
        let child = NSMenu(title: name)
        child.autoenablesItems = false
        item.submenu = child
        addItem(item)
        return child
    }
}

@MainActor
extension Controller {
    func makeMenu(status: String, busy: Bool, cancellable: Bool, undo: Bool, hotkey: Bool) -> NSMenu {
        let menu = NSMenu(title: "Mesa IA")
        menu.autoenablesItems = false
        menu.command("Mesa IA   ·   " + status)
        if busy {
            if cancellable {
                menu.command(text("Cancel and restore", "Cancelar y restaurar")) { [weak self] in
                    self?.cancel()
                }
            }
            return menu
        }

        menu.command(text("Arrange windows", "Organizar ventanas") + (hotkey ? "     ⌃⌥⌘3" : "")) {
            [weak self] in
            self?.arrange()
        }
        menu.command(text("Preview…", "Vista previa…")) { [weak self] in self?.preview() }
        menu.command(text("Export layout…", "Exportar disposición…")) { [weak self] in self?.exportPlan() }
        menu.command(text("Undo last layout", "Deshacer la última disposición"), enabled: undo) {
            [weak self] in
            self?.undo()
        }
        menu.addItem(.separator())
        configureWindows(menu.group(text("Windows", "Ventanas") + "   ·   \(settings.slots.count)"))
        configureScreen(menu.group(text("Display", "Pantalla")))
        configureLayout(menu.group(text("Layout", "Disposición")))
        menu.addItem(.separator())
        let shortcut =
            settings.hotkey && !hotkey
            ? text("Shortcut unavailable · disable", "Atajo no disponible · desactivar")
            : text("Enable shortcut", "Activar atajo")
        menu.command(shortcut + "     ⌃⌥⌘3", on: hotkey) { [weak self] in self?.toggleShortcut() }
        if !AXIsProcessTrusted() {
            menu.command(text("Request Accessibility…", "Solicitar Accesibilidad…")) { [weak self] in
                self?.askForAccessibility()
            }
        }
        menu.command(text("Quit Mesa IA", "Salir de Mesa IA"), key: "q") { NSApp.terminate(nil) }
        return menu
    }

    private func configureScreen(_ menu: NSMenu) {
        for option in Settings.Destination.allCases {
            menu.command(option.label, on: pinned == nil && settings.display == option) { [weak self] in
                self?.pinned = nil
                self?.update { $0.display = option }
            }
        }
        menu.addItem(.separator())
        menu.command(text("Pin until quit", "Fijar hasta salir"))
        let screens = Display.available
        for (index, display) in screens.enumerated() {
            menu.command("\(index + 1).  \(display.label)", on: pinned == display.id) { [weak self] in
                self?.pinned = display.id
                self?.refresh()
            }
        }
        if let pinned, !screens.contains(where: { $0.id == pinned }) {
            menu.command(text("Pinned display disconnected", "Pantalla fijada desconectada"))
        }
    }

    private func configureLayout(_ menu: NSMenu) {
        menu.command(text("Columns", "Columnas"), on: settings.axis == .columns) { [weak self] in
            self?.update { $0.axis = .columns }
        }
        menu.command(text("Rows", "Filas"), on: settings.axis == .rows) { [weak self] in
            self?.update { $0.axis = .rows }
        }
        menu.addItem(.separator())
        let gaps = menu.group(text("Between windows", "Entre ventanas"))
        let edges = menu.group(text("Outer margin", "Margen exterior"))
        for size in [0, 4, 8, 12, 16, 24, 32] {
            gaps.command("\(size) pt", on: settings.gap == size) { [weak self] in
                self?.update { $0.gap = size }
            }
            edges.command("\(size) pt", on: settings.inset == size) { [weak self] in
                self?.update { $0.inset = size }
            }
        }
    }

    private func configureWindows(_ menu: NSMenu) {
        for (index, slot) in settings.slots.enumerated() {
            let title = "\(index + 1).  \(slot.name)   ·   \(slot.weight)×"
            let options = menu.group(title)
            options.command(text("Replace app…", "Cambiar app…")) { [weak self] in
                self?.chooseApplication(replacing: index)
            }
            options.command(text("Move earlier", "Adelantar"), enabled: index > 0) { [weak self] in
                self?.update { $0.slots.swapAt(index, index - 1) }
            }
            options.command(text("Move later", "Retrasar"), enabled: index + 1 < settings.slots.count) {
                [weak self] in
                self?.update { $0.slots.swapAt(index, index + 1) }
            }
            let weights = options.group(text("Relative size", "Tamaño relativo"))
            for weight in 1...4 {
                weights.command("\(weight)×", on: slot.weight == weight) { [weak self] in
                    self?.update { $0.slots[index].weight = weight }
                }
            }
            let minima = options.group(
                settings.axis == .columns
                    ? text("Minimum width", "Ancho mínimo") : text("Minimum height", "Alto mínimo"))
            for size in [0, 240, 320, 400, 480, 560, 640, 720, 800, 960] {
                minima.command(
                    size == 0 ? text("Automatic", "Automático") : "\(size) pt", on: slot.minimum == size
                ) { [weak self] in
                    self?.update { $0.slots[index].minimum = size }
                }
            }
            options.addItem(.separator())
            options.command(text("Remove", "Quitar"), enabled: settings.slots.count > 1) { [weak self] in
                self?.update { $0.slots.remove(at: index) }
            }
        }
        menu.addItem(.separator())
        menu.command(text("Add window…", "Añadir ventana…"), enabled: settings.slots.count < 8) {
            [weak self] in
            self?.chooseApplication(replacing: nil)
        }
        menu.command(text("Use ChatGPT, Claude and Gemini", "Usar ChatGPT, Claude y Gemini")) { [weak self] in
            self?.update { $0.slots = Settings.defaults }
        }
        menu.addItem(.separator())
        menu.command(text("Open missing apps", "Abrir las apps que falten"), on: settings.launchMissing) {
            [weak self] in
            self?.update { $0.launchMissing.toggle() }
        }
        menu.command(
            text("Include hidden and minimized", "Incluir ocultas y minimizadas"),
            on: settings.includeConcealed
        ) { [weak self] in
            self?.update { $0.includeConcealed.toggle() }
        }
    }
}
