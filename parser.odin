#+feature dynamic-literals
package calc

import "core:fmt"
import "core:math"
import "core:slice"
import "core:strconv"
import "core:strings"

Operator :: enum {
	Nil,
	Add,
	Sub,
	Mult,
	Div,
	Pow,
}

Err :: struct {
	content: string,
}

new_err :: proc(content: string, allocator := context.allocator) -> ^Err {
	err := new(Err, allocator)
	err^ = Err{content}

	return err
}

ScopeMode :: enum {
	Def,
	Func,
}

Scope :: struct {
	start, end: int,
	content:    string,
	scope_mode: ScopeMode,
}

// Range struct "a..b:c"
Range :: struct {
	start, end:   int,
	from, to, by: f64,
}

parse_range :: proc(range: ^Range) -> string {
	distance := range.to - range.from
	steps := int((distance / range.by))

	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	strings.write_rune(&b, '<')

	for i := 0; i <= steps; i += 1 {
		fmt.sbprintf(&b, "%.15g", range.from + range.by * f64(i))

		if i < steps {
			strings.write_rune(&b, ',')
		}
	}

	strings.write_rune(&b, '>')

	return strings.clone(strings.to_string(b), context.temp_allocator)
}

Iterator :: struct {
	start, end: int,
	content:    []string,
	divider:    int, // divide number bu this before doing modulo to find correct option
}

Part :: struct {
	parent:      ^Part,
	left, right: ^Part,
	start, end:  int,
	content:     string,
	operator:    Operator,
}

CustomData :: struct {
	functions: map[string]Function,
	consts:    map[string]string,
}
Function :: struct {
	args:      int,
	operation: string,
}

delete_part :: proc(part: ^Part) {
	if part == nil {
		return
	}

	delete_part(part.left)
	delete_part(part.right)
	free(part)
}

delete_iter :: proc(iter: ^Iterator) {
	delete(iter.content)
	free(iter)
}

repeat :: proc(r: rune, n: int) -> string {
	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	for i in 0 ..< n {
		strings.write_rune(&b, r)
	}

	return strings.clone(strings.to_string(b))
}

print_part :: proc(part: ^Part) {
	stack := [dynamic]^Part{}
	defer delete(stack)

	current_part: ^Part = part
	prefix := ""
	repeat_offset: int = 0

	for {
		if current_part == nil {
			if len(stack) == 0 {
				break
			}
			current_part = pop_dynamic_array(&stack).right
			repeat_offset = 1
			prefix = "R"

		} else {
			repeat_str := repeat('-', len(stack) + repeat_offset)
			defer delete(repeat_str)
			fmt.printfln("%s: %s %v", prefix, repeat_str, current_part)

			append(&stack, current_part)
			current_part = current_part.left
			repeat_offset = 0
			prefix = "L"
		}
	}
}

solve_part :: proc(part: ^Part) -> (result: f64, err: ^Err) {
	switch part.operator {
	case .Nil:
		minus_count := 0
		for r in part.content {
			if r == '-' {
				minus_count += 1
			} else {
				break
			}
		}
		flip := (minus_count % 2) != 0
		result, ok := strconv.parse_f64(part.content[minus_count:])
		if flip {
			result = -result
		}
		if ok {
			return result, nil
		} else {
			return 0, new_err(
				fmt.tprintf("Can't parse \"%s\" to float", part.content),
				context.temp_allocator,
			)
		}
	case .Add:
		left, l_err := solve_part(part.left)
		right, r_err := solve_part(part.right)

		if l_err == nil && r_err == nil {
			return left + right, nil
		} else if l_err != nil {
			return 0, l_err
		} else {
			return 0, r_err
		}
	case .Sub:
		left, l_err := solve_part(part.left)
		right, r_err := solve_part(part.right)

		if l_err == nil && r_err == nil {
			return left - right, nil
		} else if l_err != nil {
			return 0, l_err
		} else {
			return 0, r_err
		}
	case .Mult:
		left, l_err := solve_part(part.left)
		right, r_err := solve_part(part.right)

		if l_err == nil && r_err == nil {
			return left * right, nil
		} else if l_err != nil {
			return 0, l_err
		} else {
			return 0, r_err
		}
	case .Div:
		left, l_err := solve_part(part.left)
		right, r_err := solve_part(part.right)

		if l_err == nil && r_err == nil {
			if right == 0 {
				return 0, new_err(
					fmt.tprintf("%d: Divide by 0", part.start),
					context.temp_allocator,
				)
			}
			return left / right, nil
		} else if l_err != nil {
			return 0, l_err
		} else {
			return 0, r_err
		}

	case .Pow:
		left, l_err := solve_part(part.left)
		right, r_err := solve_part(part.right)

		if l_err == nil && r_err == nil {
			return math.pow(left, right), nil
		} else if l_err != nil {
			return 0, l_err
		} else {
			return 0, r_err
		}
	}
	return {}, new_err("Unknown error", context.temp_allocator)
}

solve_iterator :: proc(i: ^Iterator, gen: int) -> (result: string, succes: bool) {
	n := len(i.content)
	if n == 0 {
		return "", false
	}

	local_gen: int = gen / i.divider
	return i.content[local_gen % n], true
}

first_order_ops := []rune{'^'}

second_order_ops := []rune{'*', '/'}

third_order_ops := []rune{'+', '-'}

ops_map := map[rune]Operator {
	'*' = .Mult,
	'/' = .Div,
	'+' = .Add,
	'-' = .Sub,
	'^' = .Pow,
}

// Rounded to 15 numbers after dot
const_map := map[string]string {
	"PI"  = "3.14159265358979323846264338327950288",
	"HI"  = "3.14159265358979323846264338327950288", // alias for "PI" to allow for writing of "cou(HI)"
	"TAU" = "6.28318530717958647692528676655900576",
	"E"   = "2.71828182845904523536",
}

split_part :: proc(p: ^Part, parsers: ^[]rune) {
	current_part: ^Part = p
	stack := [dynamic]^Part{}
	defer delete(stack)
	for {
		if current_part != nil {
			if current_part.operator == Operator.Nil {
				occurences := [dynamic]int{}
				defer delete(occurences)

				find_all_ops(current_part.content, parsers^, &occurences)

				#reverse for id in occurences {
					operator: rune = rune(current_part.content[id])
					ops, ok := ops_map[operator]
					if !ok {
						//			fmt.println("Not Ok", operator)
						return
					}
					left_part: ^Part = new(Part)
					left_part.content = current_part.content[:id]
					left_part.start = current_part.start
					left_part.end = id - 1
					right_part: ^Part = new(Part)
					right_part.content = current_part.content[id + 1:]
					right_part.start = id + 1
					right_part.end = current_part.end
					current_part.left = left_part
					current_part.right = right_part
					current_part.operator = ops

					current_part = current_part.left
					append(&stack, current_part.right)
				}
			} else {
				append(&stack, current_part.left, current_part.right)
			}
		}
		if len(stack) > 0 {
			current_part = pop(&stack)
		} else {
			break
		}
	}
}

solve :: proc(
	s: string,
	max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	r: string,
	err: ^Err,
) {
	old_func := s
	was_allocated: bool = false
	final_func, all := strings.replace_all(s, " ", "", context.temp_allocator)

	final_const_arr: []string
	if customs != nil {
		final_const_arr = make([]string, len(const_map) + len(customs.consts))
	} else {
		final_const_arr = make([]string, len(const_map))
	}
	defer delete(final_const_arr)

	k := 0

	for key, value in const_map {
		final_const_arr[k] = key
		k += 1
	}
	if customs != nil {
		for key, value in customs.consts {
			final_const_arr[k] = key
			k += 1
		}
	}

	slice.sort_by(final_const_arr[:], str_len_ord)

	cur_depth: i32 = 0
	for {
		if cur_depth > max_depth && max_depth != -1 {
			return "", new_err("Depth limit reached", context.temp_allocator)
		}
		anything_changed: bool = false
		#reverse for const in final_const_arr {
			old_func := final_func

			new_value, ok := const_map[const]
			if !ok {
				new_value, _ = customs.consts[const]
			}

			final_func, all = strings.replace_all(
				final_func,
				const,
				new_value,
				context.temp_allocator,
			)
			if all {
				was_allocated = was_allocated || all
				anything_changed = true
			}
		}
		if !anything_changed {
			break
		}
		cur_depth += 1
	}


	ranges := [dynamic]Range{}
	defer delete(ranges)
	find_all_ranges(final_func, &ranges)

	offset := 0

	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	for &range in ranges {
		strings.write_string(&b, final_func[offset:range.start])
		strings.write_string(&b, parse_range(&range))
		offset = range.end
	}

	strings.write_string(&b, final_func[offset:])

	r, err = solve_iter(strings.to_string(b), cur_depth, max_depth, customs, debug)

	return r, err
}

solve_iter :: proc(
	s: string,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	r: string,
	err: ^Err,
) {

	if cur_depth >= max_depth {
		return "", new_err("Depth limit reached", context.temp_allocator)
	}

	gen_iterations := 1

	iterators := [dynamic]Iterator{}
	defer delete(iterators)

	// Get all iterators in function
	find_all_iterators(s, &iterators)

	if len(iterators) == 0 {
		r, err = solve_no_iter(s, cur_depth + 1, max_depth, customs, debug)
		if err == nil {
			r = strip_zeros(r)
		}
		return r, err
	}

	// assing dividers for all iterators, to make the furthest ones change the most frequently
	#reverse for &iter in iterators {
		iter.divider = gen_iterations
		gen_iterations *= len(iter.content)
	}

	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	strings.write_rune(&b, '<')

	for g := 0; g < gen_iterations; g += 1 {
		offset := 0

		local_b := strings.builder_make()
		defer strings.builder_destroy(&local_b)

		for &iter in iterators {
			result, ok := solve_iterator(&iter, g)

			strings.write_string(&local_b, s[offset:iter.start])
			strings.write_string(&local_b, result)

			offset = iter.end + 1
		}

		strings.write_string(&local_b, s[offset:])

		local_func := strings.to_string(local_b)

		result, err := solve_iter(local_func, cur_depth + 1, max_depth, customs, debug)
		if err == nil {
			strings.write_string(&b, result)
		} else {
			strings.write_string(&b, "ERR")
		}
		if g < gen_iterations - 1 {
			strings.write_string(&b, ",")
		}
	}

	strings.write_rune(&b, '>')

	return strings.clone(strings.to_string(b), context.temp_allocator), nil
}

/// Tries to solve passed string and returns provided string if failed
solve_no_iter :: proc(
	s: string,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	r: string,
	err: ^Err,
) {

	scopes := [dynamic]Scope{}
	defer delete(scopes)

	find_all_scopes(s, &scopes)
	if debug {
		fmt.println(scopes)
	}

	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	offset := 0

	for scope, id in scopes {
		if scope.scope_mode == .Def {
			strings.write_string(&b, s[offset:scope.start])
			scope_result, scope_err := solve_no_iter(
				scope.content,
				cur_depth,
				max_depth,
				customs,
				debug,
			)

			if scope_err != nil {
				return s, scope_err
			}
			strings.write_string(&b, scope_result)
		} else if scope.scope_mode == .Func {
			func_start := scope.start
			break_loop := false
			for func_start > 0 {
				if break_loop {
					break
				}

				switch s[func_start] {
				case '+', '-', '*', '/':
					func_start += 1
					break_loop = true
					continue
				}

				func_start -= 1
			}

			func_name := s[func_start:scope.start]
			strings.write_string(&b, s[offset:func_start])

			result, f_err := solve_function(
				func_name,
				scope.content,
				cur_depth,
				max_depth,
				customs,
				debug,
			)

			if f_err != nil {
				return s, f_err
			}

			strings.write_string(&b, result)
		}

		//fmt.println(scope_result, ok)
		offset = scope.end + 1
	}
	strings.write_string(&b, s[offset:])

	final_func := strings.to_string(b)

	base_part: ^Part = new(Part)
	base_part^ = {nil, nil, nil, 0, len(final_func) - 1, final_func, .Nil}
	defer delete_part(base_part)

	// Operation order reversed because the solver works from bottom of the tree where the later solved operatiors land
	split_part(base_part, &third_order_ops)
	split_part(base_part, &second_order_ops)
	split_part(base_part, &first_order_ops)

	if debug {
		print_part(base_part)
	}
	result, p_err := solve_part(base_part)
	//fmt.println(result)

	if p_err == nil {
		result_str := fmt.tprintf("%.15f", result)
		//		fmt.println(result_str)
		return result_str, nil
	}
	return s, p_err
}
