package calmy

import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:os"
import "core:path/filepath"
import "core:strconv"
import "core:strings"

motd :: proc(quotes: []string) -> string {
	if len(quotes) == 0 {
		return "stay calm..."
	}
	return rand.choice(quotes)
}

user :: proc() -> string {
	val, ok := os.lookup_env("USER", context.temp_allocator)
	if !ok || len(val) == 0 {
		return "user"
	}
	return strings.trim_space(val)
}

hostname :: proc() -> string {
	data, err := os.read_entire_file("/etc/hostname", context.temp_allocator)
	if err != nil {
		return "hostname"
	}
	return strings.trim_space(string(data))
}

os_name :: proc() -> string {
	data, err := os.read_entire_file("/etc/os-release", context.temp_allocator)
	if err != nil {
		return "Linux"
	}

	prefix :: "PRETTY_NAME="
	content := string(data)

	for line in strings.split_lines_iterator(&content) {
		if strings.has_prefix(line, prefix) {
			trimmed := strings.trim_prefix(line, prefix)
			cleaned, _ := strings.remove_all(trimmed, "\"", context.temp_allocator)
			return cleaned
		}
	}

	return "Linux"
}

kernel :: proc() -> string {
	data, err := os.read_entire_file("/proc/sys/kernel/osrelease", context.temp_allocator)
	if err != nil {
		return "unknown"
	}

	trimmed := strings.trim_space(string(data))
	if len(trimmed) == 0 {
		return "unknown"
	}

	ver, _, _ := strings.partition(trimmed, "-")
	return ver
}

shell :: proc() -> string {
	val, ok := os.lookup_env("SHELL", context.temp_allocator)
	if !ok || len(val) == 0 {
		return "sh"
	}
	base := filepath.base(val)
	return len(base) > 0 ? base : "sh"
}

uptime :: proc() -> string {
	data, err := os.read_entire_file("/proc/uptime", context.temp_allocator)
	if err != nil {
		return "0d 0h 0m"
	}

	first, _, _ := strings.partition(string(data), " ")
	secs, parse_ok := strconv.parse_f64(first)
	if !parse_ok {
		secs = 0.0
	}

	total_mins := int(math.round(secs)) / 60
	days       := total_mins / 1440
	hours      := (total_mins % 1440) / 60
	mins       := total_mins % 60

	return fmt.aprintf("%dd %dh %dm", days, hours, mins, allocator = context.temp_allocator)
}
