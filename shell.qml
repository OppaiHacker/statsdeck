//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import "StatsApp"
import "CustomTheme"

ShellRoot {
    IpcHandler {
        target: "statsdeck"
        function reload(): void {
            Theme.reloadTheme()
        }
    }

    StatsWindow {}
}
