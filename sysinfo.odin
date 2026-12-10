package mug

import "base:runtime"
import "core:fmt"
import "core:math/rand"
import "core:os"
import "core:strings"
import "core:sys/info"
import "core:sys/posix"
import "core:terminal"
import "core:terminal/ansi"
import "core:time"

package_count_cache: struct {
	count:      int,
	manager:    string,
	ok:         bool,
	initialized: bool,
	checked_at: time.Tick,
}

quote_cache: string

motd :: proc(quotes: []string) -> string {
	if len(quotes) == 0 {
		return "stay calm..."
	}
	return rand.choice(quotes)
}

entries :: proc(allocator := context.allocator) -> [dynamic]string {
	gpu_count := 0
	when ODIN_OS == .Windows {
		gpu_it: info.GPU_Iterator
		for _, _ in info.iterate_gpus(&gpu_it) {
			gpu_count += 1
		}
	}

	entries := make([dynamic]string, 0, 14 + 2 * gpu_count, allocator)
	user := os.get_env("USER", allocator)
	if len(user) == 0 {
		user = os.get_env("USERNAME", allocator)
	}
	if len(user) == 0 {
		user = "user"
	}
	host := os.get_env("HOSTNAME", allocator)
	if len(host) == 0 {
		host = os.get_env("COMPUTERNAME", allocator)
	}
	if len(host) == 0 {
		if data, err := os.read_entire_file("/etc/hostname", allocator); err == nil {
			host = strings.trim_space(string(data))
		}
	}
	if len(host) == 0 {
		host = "host"
	}

	identity := fmt.aprintf("%s@%s", user, host, allocator = allocator)
	if terminal.color_enabled {
		identity = ansi.color(identity, ansi.BOLD + ";" + ansi.FG_YELLOW, allocator)
	}
	append(&entries, identity)
	append(&entries, strings.repeat("-", len(user)+1+len(host), allocator))
	append(&entries, format_entry("odin:", ODIN_VERSION, allocator))

	if version, ok := info.os_version(allocator); ok {
		defer info.destroy_os_version(version, allocator)
		os_name := version.full
		kernel_name := fmt.aprintf(
			"%d.%d.%d",
			version.kernel.major,
			version.kernel.minor,
			version.kernel.patch,
			allocator = allocator,
		)
		if version.platform == .Linux {
			name, separator, release := strings.partition(version.full, ", Linux ")
			if separator != "" {
				os_name = name
				kernel_name = fmt.aprintf("Linux %s", release, allocator = allocator)
			}
		}
		append(&entries, format_entry(
			"os:",
			fmt.aprintf("%s %s", os_name, architecture_name(), allocator = allocator),
			allocator,
		))
		append(&entries, format_entry("kernel:", kernel_name, allocator))
	} else {
		append(&entries, format_entry("os:", "unavailable", allocator))
		append(&entries, format_entry("kernel:", "unavailable", allocator))
	}

	if packages, manager, ok := system_package_count(allocator); ok {
		append(
			&entries,
			format_entry(
				"packages:",
				fmt.aprintf("%d (%s)", packages, manager, allocator = allocator),
				allocator,
			),
		)
	} else {
		append(&entries, format_entry("packages:", "unavailable", allocator))
	}

	cpu := info.cpu_name()
	if len(cpu) == 0 {
		cpu = "unavailable"
	}
	append(&entries, format_entry("cpu:", cpu, allocator))

	if physical, logical, ok := info.cpu_core_count(); ok {
		append(
			&entries,
			format_entry(
				"cores:",
				fmt.aprintf("%d physical / %d logical", physical, logical, allocator = allocator),
				allocator,
			),
		)
	} else {
		append(&entries, format_entry("cores:", "unavailable", allocator))
	}

	if total_ram, free_ram, total_swap, free_swap, ok := info.ram_stats(); ok {
		used_ram := max(0, total_ram-free_ram)
		used_swap := max(0, total_swap-free_swap)
		ram_percent, swap_percent: i64
		if total_ram > 0 {
			ram_percent = used_ram * 100 / total_ram
		}
		if total_swap > 0 {
			swap_percent = used_swap * 100 / total_swap
		}
		append(
			&entries,
			format_entry(
				"memory:",
				fmt.aprintf(
					"%.2f GiB / %.2f GiB (%d%%)",
					gib(used_ram),
					gib(total_ram),
					ram_percent,
					allocator = allocator,
				),
				allocator,
			),
		)
		append(
			&entries,
			format_entry(
				"swap:",
				fmt.aprintf(
					"%.2f GiB / %.2f GiB (%d%%)",
					gib(used_swap),
					gib(total_swap),
					swap_percent,
					allocator = allocator,
				),
				allocator,
			),
		)
	} else {
		append(&entries, format_entry("memory:", "unavailable", allocator))
		append(&entries, format_entry("swap:", "unavailable", allocator))
	}

	if used_disk, total_disk, disk_percent, filesystem, ok := root_disk_info(allocator); ok {
		append(
			&entries,
			format_entry(
				"disk:",
				fmt.aprintf(
					"/: %.2f GiB / %.2f GiB (%d%%) - %s",
					gib(used_disk),
					gib(total_disk),
					disk_percent,
					filesystem,
					allocator = allocator,
				),
				allocator,
			),
		)
	} else {
		append(&entries, format_entry("disk:", "unavailable", allocator))
	}

	when ODIN_OS == .Windows {
		if gpu_count > 0 {
			gpu_it: info.GPU_Iterator
			for gpu, index in info.iterate_gpus(&gpu_it) {
				append(
					&entries,
					format_entry(
						fmt.aprintf("gpu %d:", index+1, allocator = allocator),
						combine_gpu_details(gpu.vendor, gpu.model, gpu.driver, allocator),
						allocator,
					),
				)
			}
		} else {
			append(&entries, format_entry("gpu:", "none detected", allocator))
		}
	} else when ODIN_OS == .Linux {
		linux_gpu_count, gpu_detection_available := append_linux_gpus(&entries, allocator)
		if linux_gpu_count == 0 {
			status := "none detected"
			if !gpu_detection_available {
				status = "detection unavailable"
			}
			append(&entries, format_entry("gpu:", status, allocator))
		}
	} else {
		append(&entries, format_entry("gpu:", "enumeration unavailable", allocator))
	}

	append(&entries, "")
	if len(quote_cache) == 0 {
		quote_cache = motd(QUOTES[:])
	}
	quote := quote_cache
	if terminal.color_enabled {
		quote = ansi.color(quote, ansi.FG_YELLOW, allocator)
	}
	append(&entries, quote)

	return entries
}

@(private = "file")
gib :: proc(bytes: i64) -> f64 {
	return f64(bytes) / f64(1024 * 1024 * 1024)
}

@(private = "file")
root_disk_info :: proc(allocator: runtime.Allocator) -> (used, total: i64, percent: i64, filesystem: string, ok: bool) {
	when ODIN_OS == .Windows {
		return 0, 0, 0, "", false
	} else when ODIN_OS == .Linux || ODIN_OS == .Darwin || ODIN_OS == .FreeBSD || ODIN_OS == .OpenBSD || ODIN_OS == .NetBSD {
		stats: posix.statvfs_t
		if posix.statvfs(cstring("/"), &stats) != .OK {
			return 0, 0, 0, "", false
		}

		block_size := i64(stats.f_frsize)
		if block_size == 0 {
			block_size = i64(stats.f_bsize)
		}
		total = i64(stats.f_blocks) * block_size
		free := i64(stats.f_bavail) * block_size
		used = max(0, total-free)
		if total > 0 {
			percent = used * 100 / total
		}
		filesystem = root_filesystem(allocator)
		if len(filesystem) == 0 {
			filesystem = "unknown"
		}
		return used, total, percent, filesystem, true
	} else {
		return 0, 0, 0, "", false
	}
}

@(private = "file")
root_filesystem :: proc(allocator: runtime.Allocator) -> string {
	when ODIN_OS == .Linux {
		data, err := os.read_entire_file("/proc/mounts", allocator)
		if err != nil {
			return ""
		}
		content := string(data)
		for line in strings.split_lines_iterator(&content) {
			fields := strings.fields(line)
			if len(fields) >= 3 && fields[1] == "/" {
				return fields[2]
			}
		}
	} else when ODIN_OS == .Darwin {
		data, err := os.read_entire_file("/etc/fstab", allocator)
		if err == nil {
			content := string(data)
			for line in strings.split_lines_iterator(&content) {
				fields := strings.fields(line)
				if len(fields) >= 3 && fields[1] == "/" {
					return fields[2]
				}
			}
		}
	}
	return ""
}

@(private = "file")
system_package_count :: proc(allocator: runtime.Allocator) -> (count: int, manager: string, ok: bool) {
	if package_count_cache.initialized &&
	   time.tick_since(package_count_cache.checked_at) < 60 * time.Second {
		return package_count_cache.count, package_count_cache.manager, package_count_cache.ok
	}
	defer {
		package_count_cache.count = count
		package_count_cache.manager = manager
		package_count_cache.ok = ok
		package_count_cache.initialized = true
		package_count_cache.checked_at = time.tick_now()
	}

	when ODIN_OS == .Linux {
		pacman_entries, err := os.read_directory_by_path("/var/lib/pacman/local", -1, allocator)
		if err == nil {
			defer os.file_info_slice_delete(pacman_entries, allocator)
			pacman_count := 0
			for entry in pacman_entries {
				if entry.name != "." && entry.name != ".." {
					pacman_count += 1
				}
			}
			if pacman_count > 0 {
				return pacman_count, "pacman", true
			}
		}

		apk_entries, apk_err := os.read_directory_by_path("/lib/apk/db", -1, allocator)
		if apk_err == nil {
			defer os.file_info_slice_delete(apk_entries, allocator)
			for entry in apk_entries {
				if entry.name == "installed" {
					installed, read_err := os.read_entire_file("/lib/apk/db/installed", allocator)
					if read_err == nil {
						apk_count := 0
						content := string(installed)
						for line in strings.split_lines_iterator(&content) {
							if strings.has_prefix(line, "P:") {
								apk_count += 1
							}
						}
						if apk_count > 0 {
							return apk_count, "apk", true
						}
					}
				}
			}
		}

		status, status_err := os.read_entire_file("/var/lib/dpkg/status", allocator)
		if status_err == nil {
			dpkg_count := 0
			content := string(status)
			package_status: bool
			for line in strings.split_lines_iterator(&content) {
				if strings.has_prefix(line, "Package:") {
					package_status = false
				} else if line == "Status: install ok installed" {
					package_status = true
				} else if line == "" {
					if package_status {
						dpkg_count += 1
					}
					package_status = false
				}
			}
			if dpkg_count > 0 {
				return dpkg_count, "dpkg", true
			}
		}

		if rpm_count, rpm_ok := count_command_lines(
			[]string{"rpm", "-qa"},
			allocator,
		); rpm_ok && rpm_count > 0 {
			return rpm_count, "rpm", true
		}

		if nix_count, nix_ok := count_command_lines(
			[]string{"nix-store", "-q", "--references", "/run/current-system"},
			allocator,
		); nix_ok && nix_count > 0 {
			return nix_count, "nix", true
		}

		if gentoo_count, gentoo_ok := count_command_lines(
			[]string{"qlist", "-I"},
			allocator,
		); gentoo_ok && gentoo_count > 0 {
			return gentoo_count, "Portage", true
		}

		if flatpak_count, flatpak_ok := count_command_lines(
			[]string{"flatpak", "list", "--app", "--columns=application"},
			allocator,
		); flatpak_ok && flatpak_count > 0 {
			return flatpak_count, "Flatpak", true
		}

		if snap_count, snap_ok := count_command_lines(
			[]string{"snap", "list"},
			allocator,
		); snap_ok && snap_count > 1 {
			return snap_count-1, "snap", true
		}
	} else when ODIN_OS == .Darwin {
		if brew_count, brew_ok := count_command_lines(
			[]string{"brew", "list", "--formula", "-1"},
			allocator,
		); brew_ok && brew_count > 0 {
			cask_count, cask_ok := count_command_lines(
				[]string{"brew", "list", "--cask", "-1"},
				allocator,
			)
			if cask_ok {
				brew_count += cask_count
			}
			return brew_count, "brew", true
		}
		if port_count, port_ok := count_command_lines(
			[]string{"port", "-q", "installed"},
			allocator,
		); port_ok && port_count > 0 {
			return port_count, "MacPorts", true
		}
	} else when ODIN_OS == .FreeBSD || ODIN_OS == .OpenBSD || ODIN_OS == .NetBSD {
		if pkg_count, pkg_ok := count_directory_entries(
			"/var/db/pkg",
			allocator,
		); pkg_ok && pkg_count > 0 {
			return pkg_count, "pkg", true
		}
	} else when ODIN_OS == .Windows {
		if winget_count, winget_ok := count_winget_output(allocator); winget_ok && winget_count > 0 {
			return winget_count, "winget", true
		}
		if choco_count, choco_ok := count_command_lines(
			[]string{"choco", "list", "--local-only", "--limit-output"},
			allocator,
		); choco_ok && choco_count > 0 {
			return choco_count, "Chocolatey", true
		}
		if scoop_count, scoop_ok := count_command_lines(
			[]string{"scoop", "list"},
			allocator,
		); scoop_ok && scoop_count > 1 {
			return scoop_count-1, "scoop", true
		}
	}
	return 0, "", false
}

@(private = "file")
count_directory_entries :: proc(path: string, allocator: runtime.Allocator) -> (count: int, ok: bool) {
	entries, err := os.read_directory_by_path(path, -1, allocator)
	if err != nil {
		return 0, false
	}
	defer os.file_info_slice_delete(entries, allocator)

	for entry in entries {
		if entry.name != "." && entry.name != ".." {
			count += 1
		}
	}
	return count, true
}

@(private = "file")
count_directory_files :: proc(path: string, allocator: runtime.Allocator) -> (count: int, ok: bool) {
	return count_directory_entries(path, allocator)
}

@(private = "file")
count_command_lines :: proc(command: []string, allocator: runtime.Allocator) -> (count: int, ok: bool) {
	state, stdout, stderr, err := os.process_exec(
		os.Process_Desc{command = command},
		allocator,
	)
	defer delete(stdout, allocator)
	defer delete(stderr, allocator)
	if err != nil || !state.success {
		return 0, false
	}

	content := string(stdout)
	for line in strings.split_lines_iterator(&content) {
		trimmed := strings.trim_space(line)
		if len(trimmed) > 0 {
			count += 1
		}
	}
	return count, true
}

@(private = "file")
count_winget_output :: proc(allocator: runtime.Allocator) -> (count: int, ok: bool) {
	state, stdout, stderr, err := os.process_exec(
		os.Process_Desc{
			command = []string{
				"winget",
				"list",
				"--accept-source-agreements",
				"--disable-interactivity",
			},
		},
		allocator,
	)
	defer delete(stdout, allocator)
	defer delete(stderr, allocator)
	if err != nil || !state.success {
		return 0, false
	}

	past_header_separator := false
	content := string(stdout)
	for line in strings.split_lines_iterator(&content) {
		trimmed := strings.trim_space(line)
		if len(trimmed) == 0 {
			continue
		}
		if !past_header_separator {
			dashes_only := true
			for c in trimmed {
				if c != '-' && c != ' ' {
					dashes_only = false
					break
				}
			}
			if dashes_only && strings.contains(trimmed, "-") {
				past_header_separator = true
			}
			continue
		}
		count += 1
	}
	return count, past_header_separator
}

@(private = "file")
append_linux_gpus :: proc(entries: ^[dynamic]string, allocator: runtime.Allocator) -> (count: int, available: bool) {
	devices, err := os.read_directory_by_path("/sys/class/drm", -1, allocator)
	if err != nil {
		return 0, false
	}
	defer os.file_info_slice_delete(devices, allocator)
	available = true

	for device in devices {
		if !is_drm_card(device.name) {
			continue
		}

		vendor_id, vendor_ok := read_linux_gpu_value(device.name, "vendor", allocator)
		device_id, device_ok := read_linux_gpu_value(device.name, "device", allocator)
		if !vendor_ok || !device_ok {
			append(entries, format_entry(
				fmt.aprintf("gpu %d:", count+1, allocator = allocator),
				fmt.aprintf("%s metadata unavailable", device.name, allocator = allocator),
				allocator,
			))
			count += 1
			continue
		}

		vendor := vendor_id
		switch vendor_id {
		case "0x8086": vendor = "Intel"
		case "0x10de": vendor = "NVIDIA"
		case "0x1002": vendor = "AMD"
		}

		driver, pci_slot := read_linux_gpu_driver(device.name, allocator)
		model := fmt.aprintf("PCI %s:%s", vendor_id, device_id, allocator = allocator)
		if driver == "nvidia" && len(pci_slot) > 0 {
			model = read_nvidia_gpu_model(pci_slot, model, allocator)
		}

		append(
			entries,
			format_entry(
				fmt.aprintf("gpu %d:", count+1, allocator = allocator),
				combine_gpu_details(vendor, model, driver, allocator),
				allocator,
			),
		)
		count += 1
	}

	return
}

@(private = "file")
combine_gpu_details :: proc(vendor, model, driver: string, allocator: runtime.Allocator) -> string {
	name := model
	if len(name) == 0 {
		name = vendor
	} else if !strings.has_prefix(name, vendor) {
		name = fmt.aprintf("%s %s", vendor, name, allocator = allocator)
	}
	if len(driver) == 0 || driver == "unknown" {
		return name
	}
	return fmt.aprintf("%s [%s]", name, driver, allocator = allocator)
}

@(private = "file")
architecture_name :: proc() -> string {
	if ODIN_ARCH == .amd64 {
		return "x86_64"
	}
	if ODIN_ARCH == .i386 {
		return "i686"
	}
	if ODIN_ARCH == .arm64 {
		return "aarch64"
	}
	if ODIN_ARCH == .arm32 {
		return "arm"
	}
	return ODIN_ARCH_STRING
}

@(private = "file")
is_drm_card :: proc(name: string) -> bool {
	if !strings.has_prefix(name, "card") {
		return false
	}
	suffix := strings.trim_prefix(name, "card")
	if len(suffix) == 0 {
		return false
	}
	for c in suffix {
		if c < '0' || c > '9' {
			return false
		}
	}
	return true
}

@(private = "file")
read_linux_gpu_value :: proc(card, field: string, allocator: runtime.Allocator) -> (value: string, ok: bool) {
	path := fmt.aprintf("/sys/class/drm/%s/device/%s", card, field, allocator = allocator)
	data, err := os.read_entire_file(path, allocator)
	if err != nil {
		return "", false
	}
	return strings.trim_space(string(data)), true
}

@(private = "file")
read_linux_gpu_driver :: proc(card: string, allocator: runtime.Allocator) -> (driver, pci_slot: string) {
	path := fmt.aprintf("/sys/class/drm/%s/device/uevent", card, allocator = allocator)
	data, err := os.read_entire_file(path, allocator)
	if err != nil {
		return "unknown", ""
	}

	content := string(data)
	for line in strings.split_lines_iterator(&content) {
		if strings.has_prefix(line, "DRIVER=") {
			driver = strings.trim_prefix(line, "DRIVER=")
		} else if strings.has_prefix(line, "PCI_SLOT_NAME=") {
			pci_slot = strings.trim_prefix(line, "PCI_SLOT_NAME=")
		}
	}
	if len(driver) == 0 {
		driver = "unknown"
	}
	return
}

@(private = "file")
read_nvidia_gpu_model :: proc(pci_slot, fallback: string, allocator: runtime.Allocator) -> string {
	path := fmt.aprintf("/proc/driver/nvidia/gpus/%s/information", pci_slot, allocator = allocator)
	data, err := os.read_entire_file(path, allocator)
	if err != nil {
		return fallback
	}

	content := string(data)
	for line in strings.split_lines_iterator(&content) {
		if strings.has_prefix(line, "Model:") {
			return strings.trim_space(strings.trim_prefix(line, "Model:"))
		}
	}
	return fallback
}
