package mug

import "core:fmt"
import "core:terminal"
import "core:terminal/ansi"
import "core:time"

/// Application version shown by -version
APP_VERSION :: "0.1.0"

/// Time taken for a frame to change
ANIMATION_SPEED :: 350 * time.Millisecond

/// Characters used for steam generation
STEAM_CHARS := [?]string{"#", "*", ":", "°", "·", ".", " ", " ", " "}

/// A collection of quotes, one of which is randomly
/// selected and displayed the next time calmy is run
QUOTES := [?]string {
	"take a deep breath...",
	"slow down and sip your tea",
	"cozy moments, quiet mind",
	"warm cup, calm thoughts",
	"no rush, enjoy the stillness",
	"let the world wait a little",
	"breathe in, breathe out",
}

/// How wide the entry label will be, including its colon
@(private = "file")
LABEL_WIDTH :: 10

format_entry :: proc(label, value: string, allocator := context.temp_allocator) -> string {
	padded_label := fmt.aprintf("%-*s  ", LABEL_WIDTH, label, allocator = allocator)
	if terminal.color_enabled {
		padded_label = ansi.color(padded_label, ansi.BOLD + ";" + ansi.FG_CYAN, allocator)
	}
	return fmt.aprintf("%s%s", padded_label, value, allocator = allocator)
}
