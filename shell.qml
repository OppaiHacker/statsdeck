//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import "StatsApp"
import "CustomTheme"

// Standalone stats deck. Run with `qs -c statsdeck`.
ShellRoot {
    // qs -c statsdeck ipc call statsdeck reload   (colors + wallpaper)
    IpcHandler {
        target: "statsdeck"
        function reload(): void {
            Theme.reloadTheme()
        }
    }

    StatsWindow {}
}
