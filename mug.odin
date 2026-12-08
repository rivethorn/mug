package mug

import "core:fmt"
import "core:math/rand"
import "core:strings"

new_steam_row :: proc(allocator := context.temp_allocator) -> string {
	c1 := rand.choice(STEAM_CHARS[:])
	c2 := rand.choice(STEAM_CHARS[:])
	c3 := rand.choice(STEAM_CHARS[:])
	return fmt.aprintf("    %s%s%s  ", c1, c2, c3, allocator = allocator)
}

build_mug :: proc(top_steam, bottom_steam: string, target_height: int) -> []string {
	empty_row := strings.repeat(" ", 9, context.temp_allocator)
	base := [?]string{
		empty_row,
		empty_row,
		empty_row,
		top_steam,
		bottom_steam,
		"  _.---. ",
		"( |`---'|",
		" \\|     |",
		"  `*___*'",
	}

	return pad_end(base[:], target_height, empty_row, context.temp_allocator)
}

@(private = "file")
pad_end :: proc(
	items: []$T,
	target_length: int,
	pad_with: T,
	allocator := context.temp_allocator,
) -> []T {
	total := max(len(items), target_length)
	result := make([]T, total, allocator)
	copy(result, items)

	for i in len(items) ..< target_length {
		result[i] = pad_with
	}
	return result
}
