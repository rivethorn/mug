package mug

import "core:fmt"
import "core:os"
import "core:strings"
import "core:sys/posix"
import "core:terminal/ansi"
import "core:time"

running: b32 = true

handle_signal :: proc "c" (sig: posix.Signal) {
	running = false
}

main :: proc() {
	for i := 1; i < len(os.args); i += 1 {
		if os.args[i] == "-version" || os.args[i] == "--version" {
			fmt.printfln("mug %s", APP_VERSION)
			return
		}
	}

	posix.signal(.SIGINT, handle_signal)
	posix.signal(.SIGTERM, handle_signal)

	orig_termios: posix.termios
	is_tty := posix.tcgetattr(posix.STDIN_FILENO, &orig_termios) == .OK
	if is_tty {
		raw := orig_termios
		raw.c_lflag -= {.ICANON, .ECHO}
		raw.c_cc[.VMIN] = 0
		raw.c_cc[.VTIME] = 0
		posix.tcsetattr(posix.STDIN_FILENO, .TCSANOW, &raw)
	}

	defer {
		if is_tty {
			posix.tcsetattr(posix.STDIN_FILENO, .TCSANOW, &orig_termios)
		}
		fmt.printf("%s%s", ansi.sgr(ansi.RESET), ansi.show_cursor())
	}

	fmt.printf("%s%s", ansi.clear_screen(), ansi.hide_cursor())

	info := entries()
	defer delete(info)
	last_info_refresh := time.tick_now()

	top_steam := new_steam_row(context.allocator)
	bottom_steam := new_steam_row(context.allocator)
	defer {
		delete(top_steam)
		delete(bottom_steam)
	}

	frame_builder := strings.builder_make()
	defer strings.builder_destroy(&frame_builder)

	for running {
		if time.duration_seconds(time.tick_since(last_info_refresh)) >= 1.0 {
			delete(info)
			info = entries()
			last_info_refresh = time.tick_now()
		}

		strings.builder_reset(&frame_builder)

		mug_lines := build_mug(top_steam, bottom_steam, len(info))
		for i in 0 ..< len(info) {
			fmt.sbprintf(&frame_builder, "  %s   %s\r\n", mug_lines[i], info[i])
		}

		fmt.printf(
			"%s%s%s%s",
			SYNC_START,
			ansi.clear_screen(),
			strings.to_string(frame_builder),
			SYNC_END,
		)

		if key_pressed_within(ANIMATION_SPEED) || !running {
			break
		}

		delete(top_steam)
		top_steam = bottom_steam
		bottom_steam = new_steam_row(context.allocator)

		free_all(context.temp_allocator)
	}
}

@(private = "file")
key_pressed_within :: proc(timeout: time.Duration) -> bool {
	pfd := posix.pollfd {
		fd     = posix.STDIN_FILENO,
		events = {.IN},
	}

	ms := i32(time.duration_milliseconds(timeout))
	if posix.poll(&pfd, 1, ms) > 0 && (.IN in pfd.revents) {
		buf: [1]u8
		os.read(os.stdin, buf[:])
		return true
	}
	return false
}
