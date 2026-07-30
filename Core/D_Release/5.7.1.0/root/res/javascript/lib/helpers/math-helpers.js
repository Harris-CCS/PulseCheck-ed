define(["handlebars"],
function(Handlebars) {

	// Allow for adding/substracting/etc 2 values and returning result
	function calculator(x, operator, y) {
		// Cast to prevent string addition
		x = parseFloat(x);
		y = parseFloat(y);

		return  {
			"+": x + y,
			"-": x - y,
			'*': x * y,
			"/": x / y,
			"%": x % y
		}[operator];
	}

	// Can be called in place of handlebars IF -> {{#Math-Compare ...}}{{/Math-Compare}}
	// And works with else -> {{/Math-Compare}}{{else}}{{/Math-Compare}}
	function compare(x, operator, y, options) {

		var result =  {
			"<": x < y,
			'>': x > y,
			"<=": x <= y,
			">=": x >= y,
			"!=": x != y,
			"==": x == y
		}[operator];

		if (result) {
			return options.fn(this);
		} else {
			return options.inverse(this);
		}
	}



	Handlebars.registerHelper("Math-Calculate", calculator);
	Handlebars.registerHelper("Math-Compare", compare);


});