#+feature dynamic-literals
package calc

import "core:encoding/ini"
import "core:fmt"
import "core:math"
import "core:mem"
import "core:os"
import "core:strings"

import "editor"

import rl "vendor:raylib"

EditMode :: enum {
	Append,
	Replace,
}

print_help :: proc() {
	print_arr := []string {
		"Usage: {exec} [options]",
		"",
		"Options:",
		"-h, --help                     Prints this message",
		"-d, --debug                    Prints debug messages",
		"-H, --headless <func>	        Runs program in headless mode",
		"-p, --path                     Prints filepath, that is expected for configuration",
		"-nc, --no-copy                 Disables copying to clipboard, and prints output instead",
	}

	for line in print_arr {
		fmt.println(line)
	}
}

print_path :: proc() {
	conf_file, conf_ok := get_config_file_path("calc.ini")
	customs_file, ok := get_config_file_path("customs.json")
	fmt.println("Config file:", conf_file)
	fmt.println("Customs file:", customs_file)
}

main :: proc() {
	when ODIN_DEBUG {
		track: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track, context.allocator)
		context.allocator = mem.tracking_allocator(&track)

		defer {
			if len(track.allocation_map) > 0 {
				fmt.eprintf("=== %v allocations not freed: ===\n", len(track.allocation_map))
				for _, entry in track.allocation_map {
					fmt.eprintf("- %v bytes @ %v\n", entry.size, entry.location)
				}
			}
			mem.tracking_allocator_destroy(&track)
		}
	}

	args := os.args

	headless := false
	h_func := ""
	debug := false
	os_copy := true

	for cur_arg := 1; cur_arg < len(args); cur_arg += 1 {
		arg := args[cur_arg]

		switch arg {
		case "-h", "--help":
			print_help()
			return
		case "-p", "--path":
			print_path()
			return
		case "-d", "--debug":
			debug = true
		case "-H", "--headless":
			headless = true
			if cur_arg + 1 < len(args) {
				h_func = args[cur_arg + 1]
				cur_arg += 1
			} else {
				fmt.println("function for headless mode was not provided")
				fmt.println("Example usage: calc -h \"2+2\"")
				return
			}
		case "-nc", "--no-copy":
			os_copy = false
		case:
			fmt.printfln("Option %s is not supported", arg)
		}
	}

	c: Config = Config {
		30, //fps
		false, //vsync
		800, //width
		200, //height
		40, //func font size
		20, //result font size
		20, //err font size
		0.45, //key wait time
		0.05, //key repeat time
		0.5, //error wait time
		0.33, //blink time
		{0, 0, 0, 255}, //background color
		{255, 255, 255, 255}, //input box color
		{0, 0, 0, 255}, //func color
		{255, 255, 255, 255}, //result tolor
		{255, 0, 0, 255}, //error color
		100, //max depth
	}

	conf_file, conf_ok := get_config_file_path("calc.ini")
	if conf_ok {
		config_map, map_err, map_ok := ini.load_map_from_path(conf_file, context.temp_allocator)
		defer delete(config_map)
		if map_ok {
			update_config(&config_map, &c)
		}
		delete(conf_file)
	}

	customs: CustomData
	customs_file, ok := get_config_file_path("customs.json")
	if ok {
		load_custom_functions(customs_file, &customs)
		delete(customs_file)
	}
	defer delete_customs(&customs)

	if headless {
		run_headless(h_func, &customs, &c, debug)
	} else {
		run_gui(&customs, &c, os_copy, debug)
	}
	free_all(context.temp_allocator)
}

run_headless :: proc(func: string, customs: ^CustomData, config: ^Config, debug := false) {
	f_clone := strings.clone(func, context.temp_allocator)
	result, err := solve(f_clone, config.max_depth, customs, debug)

	//defer delete(result)
	if err == nil {
		fmt.println(strip_zeros(result))
	} else {
		fmt.println("Failed to solve equasion")
		fmt.println(err.content)
		//fmt.println("Try using --debug to check what failed")
	}
}

wrap_raylib_paste :: proc() -> string {
	return string(rl.GetClipboardText())
}

wrap_raylib_copy :: proc(s: string) {
	rl.SetClipboardText(strings.clone_to_cstring(s, context.temp_allocator))
}

run_gui :: proc(customs: ^CustomData, config: ^Config, os_copy := false, debug := false) {
	// Default config

	result: string

	measured_text: string

	err: ^Err = nil

	edit_text := editor.editor_make()
	defer editor.editor_destroy(edit_text)
	edit_text.get_clipboard = wrap_raylib_paste
	edit_text.set_clipboard = wrap_raylib_copy

	parsed_func: string

	exitWindowRequested: bool = false
	exitWindow: bool = false

	is_backspace_pressed: bool = false
	backspace_timer: f32 = 0.0

	is_delete_pressed: bool = false
	delete_timer: f32 = 0.0

	edit_mode := EditMode.Append

	blink_counter := 0

	blink_frames := int(f32(config.fps) * config.blink_time)
	blink_cycle := blink_frames * 2

	error_time: f32 = 0.0


	text_box := rl.Rectangle{20, 20, f32(config.width) - 40, f32(config.func_font_size) + 10}

	scope_start, scope_end := -1, -1

	rl.SetTraceLogLevel(.ERROR)
	if config.vsync {
		rl.SetConfigFlags(rl.ConfigFlags{.VSYNC_HINT})
	}
	rl.InitWindow(config.width, config.height, "calc")
	rl.SetExitKey(.ESCAPE)

	if !config.vsync {
		rl.SetTargetFPS(config.fps)
	}
	for (!exitWindow) {

		delta := rl.GetFrameTime()
		blink_counter = (blink_counter + 1) % blink_cycle

		if rl.WindowShouldClose() {
			exitWindow = true
		}

		if is_any_key_pressed() {
			error_time = 0.0
		}

		if rl.IsKeyPressed(.INSERT) {
			switch edit_mode {
			case .Append:
				edit_mode = .Replace
			case .Replace:
				edit_mode = .Append
			}
		}

		if rl.IsKeyPressed(.LEFT) {
			if rl.IsKeyDown(.LEFT_SHIFT) {
				if rl.IsKeyDown(.LEFT_CONTROL) {
					editor.editor_command(edit_text, .Select_Word_Left)
				} else {
					editor.editor_command(edit_text, .Select_Left)
				}
			} else {
				if rl.IsKeyDown(.LEFT_CONTROL) {
					editor.editor_command(edit_text, .Word_Left)
				} else {
					editor.editor_command(edit_text, .Left)
				}
			}

			scope_start, scope_end = find_cur_scope_range(
				parsed_func,
				edit_text.buffer.gap_start - 1,
			)
			measured_text = parsed_func[0:edit_text.buffer.gap_start]
		}
		if rl.IsKeyPressed(.RIGHT) {
			if rl.IsKeyDown(.LEFT_SHIFT) {
				if rl.IsKeyDown(.LEFT_CONTROL) {
					editor.editor_command(edit_text, .Select_Word_Right)
				} else {
					editor.editor_command(edit_text, .Select_Right)
				}
			} else {
				if rl.IsKeyDown(.LEFT_CONTROL) {
					editor.editor_command(edit_text, .Word_Right)
				} else {
					editor.editor_command(edit_text, .Right)
				}
			}


			scope_start, scope_end = find_cur_scope_range(
				parsed_func,
				edit_text.buffer.gap_start - 1,
			)
			measured_text = parsed_func[0:edit_text.buffer.gap_start]
		}
		char: rune = rl.GetCharPressed()

		if char > 0 {
			for char > 0 {
				if char >= 32 && char <= 125 {
					switch edit_mode {
					case .Append:
						editor.editor_write(edit_text, u8(char))
					case .Replace:
						editor.editor_command(edit_text, .Delete)
						editor.editor_write(edit_text, u8(char))
					}
				}
				char = rl.GetCharPressed()
			}

			free_all(context.temp_allocator)

			parsed_func = editor.editor_return(edit_text, context.temp_allocator)
			scope_start, scope_end = find_cur_scope_range(
				parsed_func,
				edit_text.buffer.gap_start - 1,
			)

			f_clone := strings.clone(parsed_func)
			defer delete(f_clone)
			all: bool

			result, err = solve(f_clone, config.max_depth, customs, debug)

			//fmt.println(result)
			if err == nil {
				result = strip_zeros(result)
			}
			measured_text = parsed_func[0:edit_text.buffer.gap_start]

			//fmt.println(result)
		}

		if rl.IsKeyPressed(.C) {
			if rl.IsKeyDown(.LEFT_CONTROL) {
				editor.editor_command(edit_text, .Copy)
			}
		}

		if rl.IsKeyPressed(.X) {
			if rl.IsKeyDown(.LEFT_CONTROL) {
				editor.editor_command(edit_text, .Cut)

				free_all(context.temp_allocator)

				parsed_func = editor.editor_return(edit_text, context.temp_allocator)
				scope_start, scope_end = find_cur_scope_range(
					parsed_func,
					edit_text.buffer.gap_start - 1,
				)

				f_clone := strings.clone(parsed_func)
				defer delete(f_clone)
				all: bool

				result, err = solve(f_clone, config.max_depth, customs, debug)

				//fmt.println(result)
				if err == nil {
					result = strip_zeros(result)
				}
				measured_text = parsed_func[0:edit_text.buffer.gap_start]
			}
		}

		if rl.IsKeyPressed(.V) {
			if rl.IsKeyDown(.LEFT_CONTROL) {
				editor.editor_command(edit_text, .Paste)

				free_all(context.temp_allocator)

				parsed_func = editor.editor_return(edit_text, context.temp_allocator)
				scope_start, scope_end = find_cur_scope_range(
					parsed_func,
					edit_text.buffer.gap_start - 1,
				)

				f_clone := strings.clone(parsed_func)
				defer delete(f_clone)
				all: bool

				result, err = solve(f_clone, config.max_depth, customs, debug)

				//fmt.println(result)
				if err == nil {
					result = strip_zeros(result)
				}
				measured_text = parsed_func[0:edit_text.buffer.gap_start]
			}
		}

		if rl.IsKeyDown(.BACKSPACE) {
			backspace_timer += delta

			allow_use: bool = !is_backspace_pressed
			if backspace_timer > (config.key_wait_time + config.key_repeat_time) {
				backspace_timer -= config.key_repeat_time
				allow_use = true
			}

			if allow_use {
				is_backspace_pressed = true
				if edit_text.buffer.gap_start > 0 {
					if rl.IsKeyDown(.LEFT_CONTROL) {
						editor.editor_command(edit_text, .Delete_Word_Left)
					} else {
						editor.editor_command(edit_text, .Backspace)
					}

					free_all(context.temp_allocator)

					parsed_func = editor.editor_return(edit_text, context.temp_allocator)
					scope_start, scope_end = find_cur_scope_range(
						parsed_func,
						edit_text.buffer.gap_start - 1,
					)

					f_clone := strings.clone(parsed_func)
					defer delete(f_clone)
					all: bool

					result, err = solve(f_clone, config.max_depth, customs, debug)
					if err == nil {
						result = strip_zeros(result)
					}
					measured_text = parsed_func[0:edit_text.buffer.gap_start]

					//fmt.println(result)
				}
			}
		} else if rl.IsKeyReleased(.BACKSPACE) && is_backspace_pressed {
			backspace_timer = 0.0
			is_backspace_pressed = false
		}

		if rl.IsKeyDown(.DELETE) {
			delete_timer += delta

			allow_use: bool = !is_delete_pressed
			if delete_timer > (config.key_wait_time + config.key_repeat_time) {
				delete_timer -= config.key_repeat_time
				allow_use = true
			}

			if allow_use {
				is_delete_pressed = true
				if edit_text.buffer.gap_end < len(edit_text.buffer.data) {
					if rl.IsKeyDown(.LEFT_CONTROL) {
						editor.editor_command(edit_text, .Delete_Word_Right)
					} else {
						editor.editor_command(edit_text, .Delete)
					}

					free_all(context.temp_allocator)

					parsed_func = editor.editor_return(edit_text, context.temp_allocator)
					scope_start, scope_end = find_cur_scope_range(
						parsed_func,
						edit_text.buffer.gap_start - 1,
					)

					f_clone := strings.clone(parsed_func)
					defer delete(f_clone)
					all: bool

					result, err = solve(f_clone, config.max_depth, customs, debug)
					if err != nil {
						result = strip_zeros(result)
					}
					measured_text = parsed_func[0:edit_text.buffer.gap_start]

					//fmt.println(result)
				}
			}
		} else if rl.IsKeyReleased(.DELETE) && is_delete_pressed {
			delete_timer = 0.0
			is_delete_pressed = false
		}

		if rl.IsKeyPressed(.ENTER) {
			if err != nil {
				if os_copy {
					clone := strings.clone_to_cstring(result, context.temp_allocator)
					rl.SetClipboardText(clone)
				} else {
					fmt.println(result)
				}

				exitWindow = true
			}
		}

		// Draw

		rl.BeginDrawing()
		rl.ClearBackground(config.background_color)

		rl.DrawRectangleRec(text_box, config.input_color)

		if edit_text.selection[0] != edit_text.selection[1] {
			start: int
			end: int

			if edit_text.selection[0] < edit_text.selection[1] {
				start = edit_text.selection[0]
				end = edit_text.selection[1]
			} else {
				start = edit_text.selection[1]
				end = edit_text.selection[0]
			}

			offset_measure: cstring = strings.clone_to_cstring(parsed_func[0:start])
			defer delete(offset_measure)
			cstr_measured: cstring = strings.clone_to_cstring(parsed_func[start:end])
			defer delete(cstr_measured)

			offset_x := rl.MeasureText(offset_measure, config.func_font_size) + 3

			if start != 0 {
				offset_x += 4
			}

			length := rl.MeasureText(cstr_measured, config.func_font_size) + 4

			rl.DrawRectangle(
				i32(text_box.x) + offset_x,
				i32(text_box.y + 4),
				length,
				i32(text_box.height - 8),
				{0, 0, 255, 255},
			)


		}


		rl.DrawText(
			strings.clone_to_cstring(parsed_func, context.temp_allocator),
			i32(text_box.x) + 5,
			i32(text_box.y) + 8,
			config.func_font_size,
			config.func_color,
		)

		// Draw blinking pointer
		if blink_counter < blink_frames {
			cstr_measured: cstring = strings.clone_to_cstring(measured_text)
			defer delete(cstr_measured)
			offset_x := rl.MeasureText(cstr_measured, config.func_font_size)

			if edit_text.buffer.gap_start == 0 {
				offset_x -= 4
			}

			cursor_rect: rl.Rectangle

			switch edit_mode {
			case .Append:
				if edit_text.buffer.gap_end < len(edit_text.buffer.data) {
					cursor_rect = rl.Rectangle {
						text_box.x + f32(offset_x) + 6,
						text_box.y + (text_box.height * 0.1),
						2,
						text_box.height - (text_box.height * 0.2),
					}
				} else {
					cursor_rect = rl.Rectangle {
						text_box.x + f32(offset_x) + 7,
						text_box.y + text_box.height - (text_box.height * 0.2),
						f32(config.func_font_size) / 2,
						2,
					}
				}
			case .Replace:
				if edit_text.buffer.gap_end < len(edit_text.buffer.data) {
					current_char := edit_text.buffer.data[edit_text.buffer.gap_start:edit_text.buffer.gap_start +
					1]
					str_char := string(current_char)
					measured_char := strings.clone_to_cstring(str_char)
					defer delete(measured_char)

					cursor_rect = rl.Rectangle {
						text_box.x + f32(offset_x) + 7,
						text_box.y + text_box.height - (text_box.height * 0.2),
						f32(rl.MeasureText(measured_char, config.func_font_size)) + 4,
						2,
					}
				} else {
					cursor_rect = rl.Rectangle {
						text_box.x + f32(offset_x) + 7,
						text_box.y + text_box.height - (text_box.height * 0.2),
						f32(config.func_font_size) / 2,
						2,
					}
				}
			}

			rl.DrawRectangleRec(cursor_rect, config.func_color)
		}

		if err == nil {
			cresult: cstring = strings.clone_to_cstring(result)
			defer delete(cresult)
			rl.DrawText(
				cresult,
				i32(text_box.x),
				i32(text_box.y + text_box.height) + 20,
				config.result_font_size,
				config.result_color,
			)
		} else if editor.editor_length(edit_text) != 0 {
			if error_time < config.error_wait_time {
				error_time += delta
			} else {
				cerr: cstring = strings.clone_to_cstring(err.content)
				defer delete(cerr)
				rl.DrawText(
					cerr,
					i32(text_box.x),
					i32(text_box.y + text_box.height) + 20,
					config.error_font_size,
					config.error_color,
				)
			}
		}

		// Draw scope range
		if scope_start != -1 {
			m_scope_start := parsed_func[:scope_start]
			cstr_measured: cstring = strings.clone_to_cstring(m_scope_start)
			defer delete(cstr_measured)
			offset_x := rl.MeasureText(cstr_measured, config.func_font_size)

			additional_offset := 7

			if scope_start == 0 {
				additional_offset = 4
			}

			cursor_rect := rl.Rectangle {
				text_box.x + f32(offset_x) + f32(additional_offset),
				text_box.y + text_box.height - 4,
				f32(rl.MeasureText("(", config.func_font_size)) + 4,
				3,
			}

			rl.DrawRectangleRec(cursor_rect, config.func_color)
		}

		if scope_end != -1 {
			m_scope_end := parsed_func[:scope_end]
			cstr_measured: cstring = strings.clone_to_cstring(m_scope_end)
			defer delete(cstr_measured)
			offset_x := rl.MeasureText(cstr_measured, config.func_font_size)

			additional_offset := 7

			if scope_end == 0 {
				additional_offset = 4
			}

			cursor_rect := rl.Rectangle {
				text_box.x + f32(offset_x) + f32(additional_offset),
				text_box.y + text_box.height - 4,
				f32(rl.MeasureText(")", config.func_font_size)) + 4,
				3,
			}

			rl.DrawRectangleRec(cursor_rect, config.func_color)
		}

		rl.EndDrawing()

	}
	rl.CloseWindow()
}

is_any_key_pressed :: proc() -> bool {
	key := int(rl.GetKeyPressed())

	return key >= 32 && key <= 126
}
