# Privacy and safety

Mesa IA runs locally. The source contains no analytics, update service, network client or embedded web browser. It never submits prompts. Apps that you choose to launch can use their own network connections.

## Which permission does it need?

The menu app uses [macOS Accessibility](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) to arrange windows. This grants broader authority than the features need, so build from source you trust. The initial menu, preview, export, planner and automated tests work without this permission. Grant it only if you intend to move windows. You can revoke it under **System Settings → Privacy & Security → Accessibility**. If a rebuilt app is denied access, check that the correct installed copy is enabled.

The app reads role, focus, hidden state, position, size and whether window attributes are writable. It checks on-screen window metadata using process ID, layer and bounds to detect invisible results. It does not read titles, documents, conversations, browser tabs or screenshot pixels. The optional shortcut registers one key combination. It does not install a global keyboard monitor.

Settings are stored in the local app preferences domain. They include selected app names and bundle IDs, weights, spacing and toggles. A pinned screen and the last undo snapshot stay in memory. An exported JSON file includes screen dimensions, coordinates and layout constraints. Review these values before sharing a file.

## Failure handling

The app attempts recovery on cancellation and failed placement. Moving or closing a window manually during placement, disconnecting a display, changing permissions or quitting the app can interrupt recovery. Save important work first. A local ad hoc signature checks bundle integrity. It cannot certify who distributed a binary.

To uninstall, quit from the menu, revoke Accessibility access and remove the app. You may also remove its preferences while the app is closed, using the command below. This permanently clears Mesa IA settings for the current macOS user.

```sh
defaults delete io.github.peperoni437.mesa-ia
```

## Reporting a concern

Use GitHub's private vulnerability reporting option when available. If unavailable, open an issue requesting a private contact channel without including exploit details, logs, screenshots or personal information.

## Resumen en español

Mesa IA funciona en local. El permiso de Accesibilidad permite mucho más de lo que necesita la app. Revisa el código antes de concederlo. La vista previa y el programa de terminal funcionan sin él. Puedes retirarlo desde **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**. La app procesa medidas y estados de ventana sin leer conversaciones ni capturas. Revisa las coordenadas del JSON antes de compartirlo.

Para desinstalarla, sal de Mesa IA, retira el permiso y elimina la app. El comando anterior borra de forma permanente las preferencias de Mesa IA del usuario actual. Si encuentras un problema de seguridad, utiliza el canal privado de GitHub cuando esté disponible. Evita publicar datos personales o información sensible.
