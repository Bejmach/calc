package calc

import "core:math"
import "core:testing"

@(test)
normal_ops :: proc(t: ^testing.T) {
	operation := "(2 + 2 + -3) * (20 / 4)^2"

	result, err := solve(operation, 100, nil, false)

	result = strip_zeros(result)

	testing.expect(t, "25" == result)
}

@(test)
consts :: proc(t: ^testing.T) {
	result, err := solve("PI", 100, nil, false)

	result = strip_zeros(result)
	testing.expect(t, result == "3.141592653589793")
}

@(test)
funcs :: proc(t: ^testing.T){
	result, err := solve("sqrt(4)", 100, nil, false)

	result = strip_zeros(result)
	testing.expect(t, result == "2")
}
