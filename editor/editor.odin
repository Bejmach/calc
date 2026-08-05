package editor

import "core:math"
import "core:strings"
Command :: enum u32 {
	None,
	Left,
	Right,
	Word_Left,
	Word_Right,
	Cut,
	Copy,
	Paste,
	Backspace,
	Delete,
	Delete_Word_Left,
	Delete_Word_Right,
	Select_Left,
	Select_Right,
	Select_Word_Left,
	Select_Word_Right,
}

ClipboardGetter :: proc() -> string
ClipboardSetter :: proc(s: string)


Editor :: struct {
	buffer:        ^GapBuffer,
	selection:     [2]int,
	get_clipboard: ClipboardGetter,
	set_clipboard: ClipboardSetter,
}

editor_make :: proc(capacity := 32, allocator := context.allocator) -> ^Editor {
	editor := new(Editor)
	buffer := gb_make(capacity, allocator)

	editor^ = Editor{buffer, [2]int{0, 0}, nil, nil}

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
	editor_delete_selection(editor)
	gb_write_byte(editor.buffer, byte)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_write_str :: proc(editor: ^Editor, s: string) {
	editor_delete_selection(editor)
	gb_write_str(editor.buffer, s)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_length :: proc(editor: ^Editor) -> int {
	return gb_length(editor.buffer)
}

editor_command :: proc(editor: ^Editor, command: Command) {
	switch command {
	case .Left:
		editor_left(editor)
	case .Right:
		editor_right(editor)
	case .Word_Left:
		editor_word_left(editor)
	case .Word_Right:
		editor_word_right(editor)
	case .Select_Left:
		editor_select_left(editor)
	case .Select_Right:
		editor_select_right(editor)
	case .Select_Word_Left:
		editor_select_word_left(editor)
	case .Select_Word_Right:
		editor_select_word_right(editor)
	case .Backspace:
		editor_delete_left(editor)
	case .Delete:
		editor_delete_right(editor)
	case .Delete_Word_Left:
		editor_delete_word_left(editor)
	case .Delete_Word_Right:
		editor_delete_word_right(editor)
	case .Cut:
		editor_cut(editor)
	case .Copy:
		editor_copy(editor)
	case .Paste:
		editor_paste(editor)
	case .None:
		break
	}
}

editor_left :: proc(editor: ^Editor) {
	gb_move_left(editor.buffer)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_right :: proc(editor: ^Editor) {
	gb_move_right(editor.buffer)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_word_left :: proc(editor: ^Editor) {
	gb_move_left(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_start - 1; i >= 0; i -= 1 {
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
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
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
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_select_left :: proc(editor: ^Editor) {
	gb_move_left(editor.buffer)
	editor.selection[1] = editor.buffer.gap_start
}

editor_select_right :: proc(editor: ^Editor) {
	gb_move_right(editor.buffer)
	editor.selection[1] = editor.buffer.gap_start
}

editor_select_word_left :: proc(editor: ^Editor) {
	gb_move_left(editor.buffer)
	should_break := false
	for i := editor.buffer.gap_start - 1; i >= 0; i -= 1 {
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
	editor.selection[1] = editor.buffer.gap_start
}

editor_select_word_right :: proc(editor: ^Editor) {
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
	editor.selection[1] = editor.buffer.gap_start
}

editor_delete_selection :: proc(editor: ^Editor) {
	if editor.selection[0] != editor.selection[1] {
		if editor.selection[1] > editor.selection[0] {
			length := editor.selection[1] - editor.selection[0]

			for i := 0; i < length; i += 1 {
				gb_delete_left(editor.buffer)
			}

		} else {
			length := editor.selection[0] - editor.selection[1]

			for i := 0; i < length; i += 1 {
				gb_delete_right(editor.buffer)
			}
		}
	}
}

editor_delete_left :: proc(editor: ^Editor) {
	gb_delete_left(editor.buffer)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_delete_right :: proc(editor: ^Editor) {
	gb_delete_right(editor.buffer)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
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
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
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
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_paste :: proc(editor: ^Editor) {
	if editor.get_clipboard != nil {
		gb_write(editor.buffer, editor.get_clipboard())
	}
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_copy :: proc(editor: ^Editor){
	if editor.selection[0] == editor.selection[1]{
		return
	}

	if editor.set_clipboard != nil{
		text: string
		if editor.selection[1] < editor.selection[0]{
			length := editor.selection[0] - editor.selection[1]
			text = string(editor.buffer.data[editor.buffer.gap_end:editor.buffer.gap_end+length])
		} else{
			length := editor.selection[1] - editor.selection[0]
			text = string(editor.buffer.data[editor.buffer.gap_start-length:editor.buffer.gap_start])
		}
		editor.set_clipboard(text)
	}
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_cut :: proc(editor: ^Editor){
	if editor.selection[0] == editor.selection[1]{
		return
	}

	if editor.set_clipboard != nil{
		text: string
		if editor.selection[1] < editor.selection[0]{
			length := editor.selection[0] - editor.selection[1]
			text = string(editor.buffer.data[editor.buffer.gap_end:editor.buffer.gap_end+length])
		} else{
			length := editor.selection[1] - editor.selection[0]
			text = string(editor.buffer.data[editor.buffer.gap_start-length:editor.buffer.gap_start])
		}
		editor.set_clipboard(text)
	}
	editor_delete_selection(editor)
	editor.selection[0] = editor.buffer.gap_start
	editor.selection[1] = editor.buffer.gap_start
}

editor_return :: proc(editor: ^Editor, allocator := context.allocator) -> string {
	l_side, r_side := gb_return(editor.buffer)
	b := strings.builder_make()
	defer strings.builder_destroy(&b)
	strings.write_bytes(&b, l_side)
	strings.write_bytes(&b, r_side)

	return strings.clone(strings.to_string(b), allocator)
}
