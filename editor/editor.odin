package editor

import "core:strings"
Command :: enum u32 {
	None,
	Left,
	Right,
	Word_Left,
	Word_Right,
	//Cut,
	//Copy,
	//Paste,
	Backspace,
	Delete,
	Delete_Word_Left,
	Delete_Word_Right,
}

Editor :: struct {
	buffer:    ^GapBuffer,
	selection: [2]int,
}

editor_make :: proc(capacity := 32, allocator := context.allocator) -> ^Editor {
	editor := new(Editor)
	buffer := gb_make(capacity, allocator)

	editor^ = Editor{buffer, [2]int{0, 0}}

	return editor
}
editor_destroy :: proc(editor: ^Editor) {
	gb_destroy(editor.buffer)
	free(editor)
}

editor_write :: proc {
	editor_write_byte,
	editor_write_str,
}

editor_write_byte :: proc(editor: ^Editor, byte: u8) {
	gb_write_byte(editor.buffer, byte)
}

editor_write_str :: proc(editor: ^Editor, s: string) {
	gb_write_str(editor.buffer, s)
}

editor_length :: proc(editor: ^Editor) -> int{
	return gb_length(editor.buffer)
}

editor_command :: proc(editor: ^Editor, command: Command) {
	switch command {
	case .Left:
		gb_move_left(editor.buffer)
	case .Right:
		gb_move_right(editor.buffer)
	case .Word_Left:
		editor_word_left(editor)
	case .Word_Right:
		editor_word_right(editor)
	case .Backspace:
		gb_delete_left(editor.buffer)
	case .Delete:
		gb_delete_right(editor.buffer)
	case .Delete_Word_Left:
		editor_delete_word_left(editor)
	case .Delete_Word_Right:
		editor_delete_word_right(editor)
	case .None:
		break
	}
}

editor_word_left :: proc(editor: ^Editor) {
	gb_move_left(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_start-1; i >= 0; i -= 1 {
		byte := editor.buffer.data[i]
		switch byte {
		case 48 ..= 57, 65 ..= 90, 97 ..= 122:
			gb_move_left(editor.buffer)
		case 32:
			gb_move_left(editor.buffer)
			should_break = true
		case:
			should_break = true
		}

		if should_break {
			break
		}
	}
}

editor_word_right :: proc(editor: ^Editor) {
	gb_move_right(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_end; i < len(editor.buffer.data); i += 1 {
		byte := editor.buffer.data[i]
		switch byte {
		case 48 ..= 57, 65 ..= 90, 97 ..= 122:
			gb_move_right(editor.buffer)
		case 32:
			gb_move_right(editor.buffer)
			should_break = true
		case:
			should_break = true
		}

		if should_break {
			break
		}
	}
}

editor_delete_word_left :: proc(editor: ^Editor) {
	gb_delete_left(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_start - 1; i >= 0; i -= 1 {
		byte := editor.buffer.data[i]
		switch byte {
		case 48 ..= 57, 65 ..= 90, 97 ..= 122:
			gb_delete_left(editor.buffer)
		case 32:
			gb_delete_left(editor.buffer)
			should_break = true
		case:
			should_break = true
		}

		if should_break {
			break
		}
	}
}

editor_delete_word_right :: proc(editor: ^Editor) {
	gb_delete_right(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_end; i < len(editor.buffer.data); i += 1 {
		byte := editor.buffer.data[i]
		switch byte {
		case 48 ..= 57, 65 ..= 90, 97 ..= 122:
			gb_delete_right(editor.buffer)
		case 32:
			gb_delete_right(editor.buffer)
			should_break = true
		case:
			should_break = true
		}

		if should_break {
			break
		}
	}
}

editor_return :: proc(editor: ^Editor, allocator := context.allocator) -> string {
	l_side, r_side := gb_return(editor.buffer)
	b := strings.builder_make()
	defer strings.builder_destroy(&b)
	strings.write_bytes(&b, l_side)
	strings.write_bytes(&b, r_side)

	return strings.clone(strings.to_string(b), allocator)
}
