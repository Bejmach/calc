package editor

import "core:fmt"
import "core:math"
GapBuffer :: struct{
	data: []u8,
	gap_start: int,
	gap_end: int,
}

gb_make :: proc(capacity := 32, allocator := context.allocator) -> ^GapBuffer{
	capacity := math.max(capacity, 1)
	data := make([]u8, capacity, allocator)

	buffer := new(GapBuffer)
	buffer^ = GapBuffer{data, 0, capacity}

	return buffer
}

gb_destroy :: proc(gb: ^GapBuffer){
	delete(gb.data)
	free(gb)
}

gb_gap_size :: proc(gb: ^GapBuffer) -> int{
	return gb.gap_end - gb.gap_start
}

gb_length :: proc(gb: ^GapBuffer) -> int{
	return len(gb.data) - gb_gap_size(gb)
}

gb_grow :: proc(gb: ^GapBuffer){
	old := gb.data
	len_old := len(old)

	len_new := max(len_old * 2, 1)

	if len_old > len_new{
		return
	}

	new := make([]u8, len_new)

	copy(new[:gb.gap_start], old[:gb.gap_start])

	tail_len := len_old - gb.gap_end
	new_gap_end := len_new - tail_len

	copy(new[new_gap_end:], old[tail_len:])
	gb.data = new
	gb.gap_end = new_gap_end

	delete(old)
}

gb_return :: proc(gb: ^GapBuffer) -> (left: []u8, right: []u8){
	return gb.data[:gb.gap_start], gb.data[gb.gap_end:]
}

gb_get :: proc(gb: ^GapBuffer, id: int) -> (result: u8, succes: bool){
	if id < 0 || id >= gb_length(gb){
		return 0, false
	}
	if id < gb.gap_start{
		return gb.data[id], true
	}
	return gb.data[id + gb_gap_size(gb)], true
}

gb_write :: proc{
	gb_write_str,
	gb_write_byte,
}

gb_write_str :: proc(gb: ^GapBuffer, s: string){
	for r in s{
		gb_write_byte(gb, u8(r))
	}
}

gb_write_byte :: proc(gb: ^GapBuffer, byte: u8){
	if gb_gap_size(gb) == 0{
		gb_grow(gb)
	}

	gb.data[gb.gap_start] = byte
	gb.gap_start += 1
}

gb_delete_left :: proc(gb: ^GapBuffer){
	if gb.gap_start > 0{
		gb.gap_start -= 1
	}
}
gb_delete_right :: proc(gb: ^GapBuffer){
	if gb.gap_end < len(gb.data){
		gb.gap_end += 1
	}
}

gb_move_left :: proc(gb: ^GapBuffer){
	if gb.gap_start > 0{
		gb.data[gb.gap_end-1] = gb.data[gb.gap_start-1]
		gb.gap_start -= 1
		gb.gap_end -= 1
	}
}

gb_move_right :: proc(gb: ^GapBuffer){
	if gb.gap_end < len(gb.data){
		gb.data[gb.gap_start] = gb.data[gb.gap_end]
		gb.gap_start += 1
		gb.gap_end += 1
	}
}

gb_move_to :: proc(gb: ^GapBuffer, to: int){
	by := to - gb.gap_start
	gb_move_by(gb, by)
}

gb_move_by :: proc(gb: ^GapBuffer, by: int){
	if by < 0{
		by := -by

		if by > gb.gap_start{
			by = gb.gap_start
		}
		
		for i:=0; i<by; i+=1{
			gb.data[gb.gap_end-1-i] = gb.data[gb.gap_start-1-i]
		}
		gb.gap_start -= by
		gb.gap_end -= by

	} else{
		by := by

		if by > (len(gb.data) - gb.gap_end){
			by = (len(gb.data) - gb.gap_end)
		}

		for i:=0; i<by; i+=1{
			gb.data[gb.gap_start + i] = gb.data[gb.gap_end + i]
		}
		gb.gap_start += by
		gb.gap_end += by
	}
}
