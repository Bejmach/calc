#+feature dynamic-literals
package calc

import "core:fmt"
import "core:math"
import "core:slice"
import "core:strconv"
import "core:strings"

void :: struct {}

func_arr := []string {
	"sqrt",
	"pow",
	"round",
	"sin",
	"sen", // "sin" alias to allow for writing of sen(PI)
	"cos",
	"cou", // "cos" alias to allow for writing of cou(HI)
	"tan",
	"chan", // "tan" alias
	"clamp",
	"fac", // factorial(silnia)
	"vecLen",
	"elim", // limit value to certain ranges. Usefull for custom functions
	"emin",
	"emax",
	"sum",
}

func_wrap :: proc(
	name: string,
	args: []f64,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	result: f64,
	err: ^Err,
) {
	arg_len := len(args)
	switch name {
	case "sqrt":
		if arg_len == 1 {
			return math.sqrt_f64(args[0]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "pow":
		if arg_len == 2 {
			return math.pow_f64(args[0], args[1]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 2 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "round":
		if arg_len == 2 {
			return func_round(args[0], args[1]), nil
		} else if arg_len == 1 {
			return func_round(args[0]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 2 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "sin", "sen":
		if arg_len == 1 {
			return math.sin_f64(args[0]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "cos", "cou":
		if arg_len == 1 {
			return math.cos_f64(args[0]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "tan", "chan":
		if arg_len == 1 {
			return math.tan_f64(args[0]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "clamp":
		if arg_len == 3 {
			return math.clamp(args[0], args[1], args[2]), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 3 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "fac":
		if arg_len == 1 {
			return f64(math.factorial(int(args[0]))), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "vecLen":
		if arg_len > 0 {
			return func_vec_len(args), nil
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs at least 1 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "elim":
		if arg_len == 3 {
			return func_elim(args[0], args[1], args[2])
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 3 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "emin":
		if arg_len == 2 {
			return func_emin(args[0], args[1])
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 2 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "emax":
		if arg_len == 2 {
			return func_emax(args[0], args[1])
		} else {
			return 0, new_err(
				fmt.tprintf("\"%v\" needs 2 argument, found %d", name, arg_len),
				context.temp_allocator,
			)
		}
	case "sum":
		return math.sum(args), nil
	case:
		if customs != nil {
			func, ok := customs.functions[name]
			if ok && func.args == arg_len {
				return solve_custom_function(
					func.operation,
					args,
					cur_depth,
					max_depth,
					customs,
					debug,
				)
			}
		}
	}


	return 0, new_err(fmt.tprintf("Function \"%v\" not found", name), context.temp_allocator)
}

solve_custom_function :: proc(
	operation: string,
	args: []f64,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	result: f64,
	err: ^Err,
) {
	operation := strings.clone(operation)
	for i := 0; i < len(args); i += 1 {
		buf: [4]byte
		old := fmt.bprintf(buf[:], "$%i", i + 1)
		buf2: [16]byte
		new := fmt.bprintf(buf2[:], "%.15g", args[i])
		old_operation := operation
		operation, _ = strings.replace_all(operation, old, new)
		delete(old_operation)
	}


	all: bool
	old_op := operation
	operation, all = strings.replace_all(operation, " ", "")
	if all {
		delete(old_op)
	}
	r, o_err := solve_no_iter(operation, cur_depth + 1, max_depth, customs, debug)
	delete(operation)

	if o_err != nil {
		return 0, o_err
	}

	r2, ok := strconv.parse_f64(r)

	if ok {
		return r2, nil
	}
	return 0, new_err(fmt.tprintf("Can't parse %v to float", r), context.temp_allocator)
}

func_vec_len :: proc(values: []f64) -> f64 {
	result := values[0]

	for i := 1; i < len(values); i += 1 {
		result = math.sqrt(math.pow_f64(result, 2) + math.pow_f64(values[i], 2))
	}

	return result
}

func_round :: proc(value: f64, zeros := 0.0) -> f64 {
	zeros := math.floor_f64(zeros)
	mult := math.pow_f64(10, zeros)
	v := math.round_f64(value * mult) / mult
	return v
}

func_elim :: proc(value, min, max: f64) -> (result: f64, err: ^Err) {
	if value <= max && value >= min {
		return value, nil
	}
	return 0, new_err(
		fmt.tprintf("number %f not in range %f..=%f", value, min, max),
		context.temp_allocator,
	)
}

func_emin :: proc(value, min: f64) -> (result: f64, err: ^Err) {
	if value >= min {
		return value, nil
	}
	return 0, new_err(fmt.tprintf("number %f smaller than %f", value, min), context.temp_allocator)
}

func_emax :: proc(value, max: f64) -> (result: f64, err: ^Err) {
	if value <= max {
		return value, nil
	}
	return 0, new_err(fmt.tprintf("number %f bigger than %f", value, max), context.temp_allocator)
}

solve_function :: proc(
	func_name: string,
	content: string,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	result: string,
	err: ^Err,
) {
	if cur_depth > max_depth && max_depth != -1 {
		return strings.clone(func_name), new_err("Depth limit reached", context.temp_allocator)
	}

	str_params := [dynamic]string{}
	defer delete(str_params)
	append(&str_params, ..split_preserving_brackets(content, {','}))

	params := [dynamic]f64{}
	defer delete(params)

	if !slice.contains(iter_ignored_scopes, func_name) {

		for param, i in str_params {
			param_result, p_err := solve_no_iter(param, cur_depth + 1, max_depth, customs, debug)

			if p_err == nil {
				f_param, f_ok := strconv.parse_f64(param_result)
				if f_ok {
					append(&params, f_param)
				} else {
					return strings.clone(
						func_name,
					), new_err(fmt.tprintf("Can't parse %v to float", param_result), context.temp_allocator)
				}
			} else {
				return strings.clone(func_name, context.temp_allocator), p_err
			}
		}

	} else {
		for i := 0; i < len(str_params); i += 1 {
			param := str_params[i]
			if len(param) == 0 {
				continue
			}
			if param[0] == '<' && param[len(param) - 1] == '>' {
				param = param[1:len(param) - 1]
				append(&str_params, ..split_preserving_brackets(param, {','}))
			} else {
				param_result, p_err := solve_iter(param, cur_depth + 1, max_depth, customs, debug)
				if p_err != nil {
					return strings.clone(func_name), p_err
				}

				old := param_result
				all: bool
				param_result, all = strings.replace_all(param_result, " ", "")
				if all {
					delete(old)
				}
				if param_result[0] == '<' {
					param_result = param_result[1:len(param_result) - 1]
					append(&str_params, ..split_preserving_brackets(param_result, {','}))
					continue
				}

				f_param, f_ok := strconv.parse_f64(param_result)
				if f_ok {
					append(&params, f_param)
				} else {
					return strings.clone(
						func_name,
					), new_err(fmt.tprintf("Can't parse %v to float", param_result), context.temp_allocator)
				}
			}
		}
	}


	r, f_err := func_wrap(func_name, params[:], cur_depth, max_depth, customs, debug)

	if f_err == nil {
		return fmt.tprintf("%.15g", r), nil
	}

	return strings.clone(func_name, context.temp_allocator), f_err
}

/*calculate_functons :: proc(
	content: string,
	cur_depth, max_depth: i32,
	customs: ^CustomData,
	debug: bool,
) -> (
	result: string,
	succes: bool,
) {
	if cur_depth > max_depth && max_depth != -1 {
		return strings.clone(content), false
	}

	functions := [dynamic]FuncData{}
	defer delete(functions)
	find_all_functions(content, customs, &functions)

	fmt.println(functions[:])


	b := strings.builder_make()
	defer strings.builder_destroy(&b)

	offset := 0

	content_len := len(content)

	succes = true

	for data in functions {

		strings.write_string(&b, content[offset:data.pos])

		params_start := data.pos + len(data.func) + 1
		if params_start >= content_len {
			return strings.clone(content), false
		}

		params_end := strings.index_rune(content[params_start:], ')')
		if params_end == -1 {
			return strings.clone(content), false
		}

		params_end += params_start

		if params_end >= content_len {
			return strings.clone(content), false
		}

		params := [dynamic]f64{}
		defer delete(params)

		str_params := content[params_start:params_end]
		str_params_arr, _ := strings.split(str_params, ",")
		defer delete(str_params_arr)
		for param in str_params_arr {
			f_param, ok := strconv.parse_f64(param)
			if ok {
				append(&params, f_param)
			} else {
				return strings.clone(content), false
			}
		}

		result, ok := func_wrap(data.func, params[:], cur_depth, max_depth, customs, debug)

		if ok {
			fmt.sbprintf(&b, "%.15g", result)
		} else {
			strings.write_string(&b, content[data.pos:params_end + 1])
			succes = false
		}

		offset = (params_end + 1)
	}
	strings.write_string(&b, content[offset:])

	return strings.clone(strings.to_string(b)), succes
}*/
