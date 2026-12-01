package calmy

import "core:terminal/ansi"

SYNC_START :: ansi.ESC + "[?2026h"
SYNC_END   :: ansi.ESC + "[?2026l"
