package calmy

import "core:fmt"
import "core:time"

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

/// How wide the entry label will be, taking into account the
/// addition of spaces at the end (longest label + 2 spaces)
@(private = "file")
LABEL_WIDTH :: 8

@(private = "file")
format_entry :: proc(label, value: string) -> string {
	return fmt.aprintf("%-*s%s", LABEL_WIDTH, label, value, allocator = context.temp_allocator)
}

/// Lines of info that will be displayed to the side of the mug
entries :: proc(allocator := context.allocator) -> []string {
	list := make([]string, 6, allocator)
	list[0] = format_entry("os", os_name())
	list[1] = format_entry("kernel", kernel())
	list[2] = format_entry("shell", shell())
	list[3] = format_entry("uptime", uptime())
	list[4] = ""
	list[5] = motd(QUOTES[:])
	return list
}
