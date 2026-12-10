// Constructors held in statics or declared inside a constructor, the inherited one needs a name (GameMaker-Bugs#15656)
function ConstructorNestedInheritanceProbe() constructor {
	static Base = function Base(_x) constructor {
		x = _x;
		static kind = function() { return "base"; };
	}
	static Child = function Child(_x, _y) : Base(_x) constructor {
		y = _y;
	}
	function NestedBase() constructor { a = 1; }
	function NestedChild() : NestedBase() constructor { b = 2; }
}

// Members that only exist as statics until a method writes them (GameMaker-Bugs#16301)
function ConstructorStaticShadowProbe() constructor {
	static list = undefined;
	static num = -1;
	static coalesce = undefined;
	static self_list = undefined;
	static cross = undefined;

	static get_list = function() {
		if (is_undefined(list)) list = [];
		return list;
	};

	static get_num = function() {
		if (num == -1) num = num + 6;
		return num;
	};

	static get_coalesce = function() {
		coalesce ??= [];
		return coalesce;
	};

	static get_self_list = function() {
		if (is_undefined(self.self_list)) self.self_list = [];
		return self.self_list;
	};

	static get_cross = function() {
		var _before = is_undefined(cross);
		make_cross();
		return _before && is_array(cross);
	};

	static make_cross = function() {
		cross = [];
	};

	static push_lazy = function(_value) {
		list ??= [];
		array_push(list, _value);
		return array_length(list);
	};
}

// Methods that share their name with a builtin function (GameMaker-Bugs#16304)
function ConstructorBuiltinNameProbe() constructor {
	static abs = function(_value) { return "member"; };
	static floor = function(_value) { return "member floor"; };
}

// A script function in a struct literal passed straight to a method or constructor (GameMaker-Bugs#16302)
function constructor_script_ref_target() {
	return 1;
}

function ConstructorScriptRefHolder() constructor {
	static take = function(_cfg) { return typeof(_cfg.fn); };
	static take_value = function(_value) { return typeof(_value); };
}

function ConstructorScriptRefCtor(_cfg) constructor {
	kind = typeof(_cfg.fn);
}

function constructor_script_ref_take(_cfg) {
	return typeof(_cfg.fn);
}

// Struct literals made again and again (GameMaker-Bugs#16583)
function ConstructorLiteralMaker(_value) constructor {
	value = _value;
	static make = function() { return { v: value, w: self.value, n: 1 }; };
}

function ConstructorLiteralPoint() constructor {
	a = 1;
}

/// GC objects one call of _f adds: 2000 calls less 1000, so the reads' own cost cancels out.
/// The GC runs at the end of a frame, so the count only grows here.
function constructor_literal_objects_per_call(_f) {
	return round((constructor_literal_objects_over(_f, 2000) - constructor_literal_objects_over(_f, 1000)) / 1000);
}

function constructor_literal_objects_over(_f, _count) {
	var _before = gc_get_stats().num_objects_in_generation[0];
	repeat (_count) _f();
	return gc_get_stats().num_objects_in_generation[0] - _before;
}

// A struct given another constructor's static (GameMaker-Bugs#16593)
function ConstructorStaticSetProbe(_data) constructor {
	data = _data;
	static get_value = function() { return "static value"; };
}

function ConstructorStaticSetChild(_data) : ConstructorStaticSetProbe(_data) constructor {
	static get_child = function() { return "child value"; };
}

// never made with new: its static is set up by the compiler, not by a first run of the constructor
function ConstructorStaticSetUnmadeChild() : ConstructorStaticSetProbe("unmade") constructor {
}

/// how many times static_get can be applied, from _value up, before it gives undefined (up to _limit)
function constructor_static_chain_length(_value, _limit) {
	var _count = 0;
	var _static = static_get(_value);
	while (!is_undefined(_static) && (_count < _limit)) {
		++_count;
		_static = static_get(_static);
	}
	return _count;
}

// Members incremented inside a ternary or ?? branch (GameMaker-Bugs#16516)
function ConstructorTernaryIncrementProbe() constructor {
	refuse = false;
	next_id = 1000;
	maybe = undefined;

	static take = function() {
		var _id = refuse ? -1 : next_id++;
		return _id;
	};

	static take_then = function() {
		var _id = !refuse ? ++next_id : -1;
		return _id;
	};

	static take_self = function() {
		var _id = refuse ? -1 : self.next_id++;
		return _id;
	};

	static take_nullish = function() {
		var _id = maybe ?? next_id++;
		return _id;
	};

	static take_read_first = function() {
		var _before = next_id;
		var _id = refuse ? -1 : next_id++;
		return _id - _before;
	};

	static take_both = function() {
		var _id = refuse ? next_id-- : next_id++;
		return _id;
	};
}

function constructor_ternary_increment_take() {
	var _id = refuse ? -1 : next_id++;
	return _id;
}

// Members incremented while they only exist as a static (GameMaker-Bugs#16542)
function ConstructorStaticIncrementProbe() constructor {
	static n = 5;
	static maybe = undefined;

	static post = function() { n++; return n; };
	static pre_value = function() { return ++n; };
	static post_value = function() { return n++; };
	static dec = function() { n--; return n; };
	static pre_dec_value = function() { return --n; };
	static post_self = function() { self.n++; return n; };
	static twice = function() { n++; n++; return n; };
	static in_ternary = function(_c) { return _c ? n + n++ : -1; };
	static in_nullish = function() { return maybe ?? n++; };
	static ternary_read_first = function(_c) { var _before = n; var _r = _c ? n + n++ : -1; return [_before, _r, n]; };
	static nullish_read_first = function() { var _before = n; var _r = maybe ?? n++; return [_before, _r, n]; };
	static concat_value = function() { var _r = "v" + string(n++); return [_r, n]; };
	static concat_ternary = function(_c) { var _r = "v" + (_c ? string(n++) : "x"); return [_r, n]; };
	static compare_ternary = function(_c) { var _r = "5" == (_c ? string(n--) : "x"); return [_r, n]; };
	static less_ternary = function(_c) { var _r = 5 < (_c ? ++n : 0); return [_r, n]; };
}

function BasicConstructorTestSuite() : TestSuite() constructor {

	// MEMBERS INCREMENTED WHILE THEY ONLY EXIST AS A STATIC (GameMaker-Bugs#16542)

	addFact("static_increment_test #1", function() {
		var _probe = new ConstructorStaticIncrementProbe();
		assert_equals(_probe.post(), 6, "#1.1 member++ should start from the static's value");
		assert_equals(_probe.n, 6, "#1.2 member++ should store the new value on the struct");
		assert_equals(static_get(ConstructorStaticIncrementProbe).n, 5, "#1.3 member++ should leave the static alone");
		assert_equals(new ConstructorStaticIncrementProbe().n, 5, "#1.4 another struct should still see the static's value");
		assert_equals(_probe.post(), 7, "#1.5 member++ again should increment the struct's own member");
	});

	addFact("static_increment_test #2", function() {
		assert_equals(new ConstructorStaticIncrementProbe().pre_value(), 6, "#2.1 ++member should return the new value");
		assert_equals(new ConstructorStaticIncrementProbe().post_value(), 5, "#2.2 member++ should return the static's value");
		assert_equals(new ConstructorStaticIncrementProbe().dec(), 4, "#2.3 member-- should start from the static's value");
		assert_equals(new ConstructorStaticIncrementProbe().pre_dec_value(), 4, "#2.4 --member should return the new value");
		assert_equals(new ConstructorStaticIncrementProbe().post_self(), 6, "#2.5 self.member++ should start from the static's value");
		assert_equals(new ConstructorStaticIncrementProbe().twice(), 7, "#2.6 member++ twice should increment twice");
	});

	addFact("static_increment_test #3", function() {
		var _probe = new ConstructorStaticIncrementProbe();
		assert_equals(_probe.in_ternary(true), 10, "#3.1 member++ in a ternary branch should start from the static's value");
		assert_equals(_probe.n, 6, "#3.2 member++ in a ternary branch should store the new value");
		_probe = new ConstructorStaticIncrementProbe();
		assert_equals(_probe.in_nullish(), 5, "#3.3 member++ in a ?? branch should start from the static's value");
		assert_equals(_probe.n, 6, "#3.4 member++ in a ?? branch should store the new value");
	});

	addFact("static_increment_test #4", function() {
		assert_array_equals(new ConstructorStaticIncrementProbe().ternary_read_first(true), [5, 10, 6], "#4.1 a read after a ternary branch's member++ should see the new value");
		assert_array_equals(new ConstructorStaticIncrementProbe().nullish_read_first(), [5, 5, 6], "#4.2 a read after a ?? branch's member++ should see the new value");
	});

	addFact("static_increment_test #5", function() {
		assert_array_equals(new ConstructorStaticIncrementProbe().concat_value(), ["v5", 6], "#5.1 member++ inside a string concat should start from the static's value");
		assert_array_equals(new ConstructorStaticIncrementProbe().concat_ternary(true), ["v5", 6], "#5.2 member++ in a ternary branch of a string concat should start from the static's value");
		assert_array_equals(new ConstructorStaticIncrementProbe().compare_ternary(true), [true, 4], "#5.3 member-- in a ternary branch of a string comparison should start from the static's value");
		assert_array_equals(new ConstructorStaticIncrementProbe().less_ternary(true), [true, 6], "#5.4 ++member in a ternary branch of a comparison should start from the static's value");
	});

	// MEMBERS INCREMENTED INSIDE A TERNARY OR ?? BRANCH (GameMaker-Bugs#16516)

	addFact("ternary_increment_test #1", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		assert_equals(_probe.take(), 1000, "#1.1 member++ in a ternary branch should return the old value");
		assert_equals(_probe.take(), 1001, "#1.2 member++ in a ternary branch should have stored the new value");
		_probe.refuse = true;
		assert_equals(_probe.take(), -1, "#1.3 the other ternary branch should be returned");
		assert_equals(_probe.next_id, 1002, "#1.4 the member should not change when the other branch is taken");
	});

	addFact("ternary_increment_test #2", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		assert_equals(_probe.take_then(), 1001, "#2.1 ++member in the first ternary branch should return the new value");
		assert_equals(_probe.next_id, 1001, "#2.2 ++member in the first ternary branch should store the new value");
		assert_equals(_probe.take_self(), 1001, "#2.3 self.member++ in a ternary branch should return the old value");
		assert_equals(_probe.next_id, 1002, "#2.4 self.member++ in a ternary branch should store the new value");
	});

	addFact("ternary_increment_test #3", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		assert_equals(_probe.take_nullish(), 1000, "#3.1 member++ on the right of ?? should return the old value");
		assert_equals(_probe.next_id, 1001, "#3.2 member++ on the right of ?? should store the new value");
		_probe.maybe = 5;
		assert_equals(_probe.take_nullish(), 5, "#3.3 the left of ?? should be returned when it is not nullish");
		assert_equals(_probe.next_id, 1001, "#3.4 the member should not change when the left of ?? is returned");
	});

	addFact("ternary_increment_test #4", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		assert_equals(_probe.take_read_first(), 0, "#4.1 member read, then member++ in a ternary branch should return the old value");
		assert_equals(_probe.next_id, 1001, "#4.2 member read, then member++ in a ternary branch should store the new value");
	});

	addFact("ternary_increment_test #5", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		assert_equals(_probe.take_both(), 1000, "#5.1 member++ in the second ternary branch should return the old value");
		assert_equals(_probe.next_id, 1001, "#5.2 member++ in the second ternary branch should store the new value");
		_probe.refuse = true;
		assert_equals(_probe.take_both(), 1001, "#5.3 member-- in the first ternary branch should return the old value");
		assert_equals(_probe.next_id, 1000, "#5.4 member-- in the first ternary branch should store the new value");
	});

	addFact("ternary_increment_test #6", function() {
		var _probe = new ConstructorTernaryIncrementProbe();
		var _take = method(_probe, constructor_ternary_increment_take);
		assert_equals(_take(), 1000, "#6.1 member++ in a ternary branch of a script function bound to a struct should return the old value");
		assert_equals(_probe.next_id, 1001, "#6.2 member++ in a ternary branch of a script function bound to a struct should store the new value");
	});

	// STATIC MEMBERS WRITTEN AND RE-READ IN THE SAME METHOD (GameMaker-Bugs#16301)

	addFact("static_shadow_read_test #1", function() {
		var _probe = new ConstructorStaticShadowProbe();
		var _result = _probe.get_list();
		assert_typeof(_result, "array", "#1.1 static member written then re-read in the same method should read the written value");
		assert_typeof(_probe.list, "array", "#1.2 static member written in a method should be set on the struct");
		assert_undefined(new ConstructorStaticShadowProbe().list, "#1.3 writing the member should not change the static");
	});

	addFact("static_shadow_read_test #2", function() {
		var _probe = new ConstructorStaticShadowProbe();
		assert_equals(_probe.get_num(), 5, "#2.1 static number read, written from its own value, then re-read should read the written value");
		assert_equals(new ConstructorStaticShadowProbe().num, -1, "#2.2 writing the member should not change the static");
	});

	addFact("static_shadow_read_test #3", function() {
		var _probe = new ConstructorStaticShadowProbe();
		assert_typeof(_probe.get_coalesce(), "array", "#3.1 static member ??= then re-read should read the written value");
	});

	addFact("static_shadow_read_test #4", function() {
		var _probe = new ConstructorStaticShadowProbe();
		assert_typeof(_probe.get_self_list(), "array", "#4.1 static member written then re-read through self. should read the written value");
	});

	addFact("static_shadow_read_test #5", function() {
		var _probe = new ConstructorStaticShadowProbe();
		assert_true(_probe.get_cross(), "#5.1 static member read, written by another method, then re-read should read the written value");
	});

	addFact("static_shadow_read_test #6", function() {
		var _probe = new ConstructorStaticShadowProbe();
		assert_equals(_probe.push_lazy(10), 1, "#6.1 lazy initialisation with ??= then array_push should push onto the new array");
		assert_equals(_probe.push_lazy(20), 2, "#6.2 second lazy push should push onto the same array");
		assert_array_equals(_probe.list, [10, 20], "#6.3 the struct should hold both pushed values");
	});

	// METHODS NAMED AFTER BUILTIN FUNCTIONS (GameMaker-Bugs#16304)

	addFact("builtin_named_method_test #1", function() {
		var _probe = new ConstructorBuiltinNameProbe();
		var _value = -3;
		assert_equals(_probe.abs(_value), "member", "#1.1 method named abs called with a variable argument should call the method");
		assert_equals(_probe.abs(-3), "member", "#1.2 method named abs called with a constant argument should call the method");
		assert_equals(_probe.floor(2.5), "member floor", "#1.3 method named floor called with a constant argument should call the method");
	});

	addFact("builtin_named_method_test #2", function() {
		var _probe = new ConstructorBuiltinNameProbe();
		assert_equals(_probe.abs(abs(-3)), "member", "#2.1 builtin abs as the argument of a method named abs should call the method");
		assert_equals(abs(-3), 3, "#2.2 builtin abs should still return the absolute value");
	});

	// SCRIPT FUNCTIONS IN STRUCT LITERALS PASSED TO METHODS AND CONSTRUCTORS (GameMaker-Bugs#16302)

	addFact("struct_literal_script_ref_test #1", function() {
		var _holder = new ConstructorScriptRefHolder();
		var _cfg = { fn: constructor_script_ref_target };
		assert_equals(typeof(constructor_script_ref_target), "ref", "#1.1 a script function should be a ref");
		assert_equals(_holder.take(_cfg), "ref", "#1.2 script function in a struct literal held in a local passed to a method should be a ref");
		assert_equals(_holder.take({ fn: constructor_script_ref_target }), "ref", "#1.3 script function in a struct literal passed straight to a method should be a ref");
	});

	addFact("struct_literal_script_ref_test #2", function() {
		var _cfg = { fn: constructor_script_ref_target };
		assert_equals(new ConstructorScriptRefCtor(_cfg).kind, "ref", "#2.1 script function in a struct literal held in a local passed to a constructor should be a ref");
		assert_equals(new ConstructorScriptRefCtor({ fn: constructor_script_ref_target }).kind, "ref", "#2.2 script function in a struct literal passed straight to a constructor should be a ref");
	});

	addFact("struct_literal_script_ref_test #3", function() {
		assert_equals(constructor_script_ref_take({ fn: constructor_script_ref_target }), "ref", "#3.1 script function in a struct literal passed straight to a function should be a ref");
	});

	addFact("struct_literal_script_ref_test #4", function() {
		var _holder = new ConstructorScriptRefHolder();
		assert_equals(_holder.take_value(constructor_script_ref_target), "ref", "#4.1 script function passed straight to a method should be a ref");
	});

	// INHERITING FROM CONSTRUCTORS HELD IN STATICS OR DECLARED INSIDE A CONSTRUCTOR (GameMaker-Bugs#15656)

	addFact("constructor_inheritance_test #1", function() {
		var _probe = new ConstructorNestedInheritanceProbe();
		var _child = new _probe.Child(1, 2);
		assert_equals(_child.x, 1, "#1.1 the inherited static constructor should run");
		assert_equals(_child.y, 2, "#1.2 the static constructor should run");
		assert_true(is_instanceof(_child, _probe.Base), "#1.3 the child should be an instance of the inherited static constructor");
		assert_equals(_child.kind(), "base", "#1.4 the child should see the statics of the inherited static constructor");
	});

	addFact("constructor_inheritance_test #2", function() {
		var _probe = new ConstructorNestedInheritanceProbe();
		var _child = new _probe.NestedChild();
		assert_equals(_child.a, 1, "#2.1 the inherited nested constructor should run");
		assert_equals(_child.b, 2, "#2.2 the nested constructor should run");
		assert_true(is_instanceof(_child, _probe.NestedBase), "#2.3 the child should be an instance of the inherited nested constructor");
	});


	// STRUCT LITERALS MADE AGAIN AND AGAIN (GameMaker-Bugs#16583)

	addFact("struct_literal_alloc_test #1", function() {
		var _point = constructor_literal_objects_per_call(function() { var _s = new ConstructorLiteralPoint(); });
		assert_equals(constructor_literal_objects_per_call(function() { var _s = {}; }), _point, "#1.1 an empty struct literal should allocate as many GC objects as new of a constructor");
		assert_equals(constructor_literal_objects_per_call(function() { var _s = { a: 1 }; }), _point, "#1.2 a struct literal with one field should allocate as many GC objects as new of a constructor that sets it");
		assert_equals(constructor_literal_objects_per_call(function() { var _s = { a: 1, b: 2, c: 3 }; }), _point, "#1.3 a struct literal with three fields should allocate as many GC objects as new of a constructor");
	}, { test_filter: function() { return platform_not_browser() && runtime_not_gmrt(); } });

	addFact("struct_literal_alloc_test #2", function() {
		var _one = new ConstructorLiteralMaker(1);
		var _two = new ConstructorLiteralMaker(2);
		var _a = _one.make();
		var _b = _two.make();
		var _c = _one.make();
		assert_equals(_a.v, 1, "#2.1 a struct literal's field should read the variable of the struct that made it");
		assert_equals(_b.v, 2, "#2.2 the same struct literal run from another struct should read that struct's variable");
		assert_equals(_c.v, 1, "#2.3 the same struct literal run again from the first struct should read its variable again");
		assert_equals(_b.w, 2, "#2.4 self in a struct literal's field should be the struct that made it");
		assert_equals(_c.w, 1, "#2.5 self in the same struct literal run again from the first struct should be that struct");
	});

	addFact("struct_literal_alloc_test #3", function() {
		var _make = function() { return { n: 1 }; };
		var _first = _make();
		var _second = _make();
		_first.n = 5;
		assert_false(_first == _second, "#3.1 each run of a struct literal should make a new struct");
		assert_equals(_second.n, 1, "#3.2 changing a struct from one run should not change a struct from another");
		assert_equals(instanceof(_second), "struct", "#3.3 a struct literal made again should still be a plain struct");
	});

	addFact("struct_literal_alloc_test #4", function() {
		var _made = [];
		for (var _i = 0; _i < 3; ++_i) {
			array_push(_made, { i: _i, sq: _i * _i });
		}
		assert_array_equals([_made[0].i, _made[1].i, _made[2].i], [0, 1, 2], "#4.1 a struct literal in a loop should read the loop variable each time");
		assert_array_equals([_made[0].sq, _made[1].sq, _made[2].sq], [0, 1, 4], "#4.2 a struct literal's fields should be worked out each time it runs");
	});


	// STATIC_SET ON A STRUCT, AND STATIC_GET ON ONE NO CONSTRUCTOR MADE (GameMaker-Bugs#16593)

	addFact("static_set_test #1", function() {
		var _made = new ConstructorStaticSetProbe("data");
		var _loaded = json_parse(json_stringify(_made));
		assert_equals(instanceof(_loaded), "struct", "#1.1 a struct from json_parse should be a plain struct");
		static_set(_loaded, static_get(_made));
		assert_equals(instanceof(_loaded), "ConstructorStaticSetProbe", "#1.2 after static_set the struct should be an instance of the static's constructor");
		assert_true(is_instanceof(_loaded, ConstructorStaticSetProbe), "#1.3 is_instanceof should agree with instanceof after static_set");
		assert_equals(_loaded.get_value(), "static value", "#1.4 the struct should have the static's methods");
		assert_true(static_get(_loaded) == static_get(_made), "#1.5 the struct's static should be the one it was given");
		assert_equals(_loaded.data, "data", "#1.6 the struct should keep its own variables");
	});

	addFact("static_set_test #2", function() {
		var _made = new ConstructorStaticSetProbe("data");
		var _literal = { a: 1 };
		static_set(_literal, static_get(_made));
		assert_equals(instanceof(_literal), "ConstructorStaticSetProbe", "#2.1 a struct literal given a constructor's static should be an instance of that constructor");
		assert_equals(_literal.get_value(), "static value", "#2.2 the struct literal should have the static's methods");
	});

	addFact("static_set_test #3", function() {
		var _loaded = json_parse("{\"a\":1}");
		var _static = static_get(_loaded);
		assert_true(is_struct(_static), "#3.1 the static of a struct from json_parse should be a struct");
		assert_true(_static == static_get(json_parse("{\"b\":2}")), "#3.2 structs from json_parse should share one static");
		var _names = struct_get_names(_static);
		assert_false(array_contains(_names, "a"), "#3.3 the static of a struct from json_parse should not have the struct's variables");
		assert_false(array_contains(_names, "hasOwnProperty") || array_contains(_names, "__defineGetter__"), "#3.4 the static of a struct from json_parse should not list the runner's own JavaScript functions");
		assert_false(is_struct([1, 2]), "#3.5 an array should still not be a struct after static_get of a struct from json_parse");
		assert_array_equals(struct_get_names({ b: 2 }), ["b"], "#3.6 another struct's variables should be unchanged after static_get of a struct from json_parse");
		assert_array_equals(struct_get_names(_loaded), ["a"], "#3.7 the struct from json_parse should keep only its own variables");
	});

	addFact("static_set_test #4", function() {
		var _made = new ConstructorStaticSetProbe("data");
		var _before = string(static_get(_made));
		var _builtin = string(method(undefined, abs));
		var _after = string(static_get(_made));
		assert_equals(_after, _before, "#4.1 a static should print the same after a built-in function has been printed");
		static_set(json_parse("{}"), static_get(_made));
		assert_equals(string(static_get(_made)), _before, "#4.2 a static should print the same after static_set gave it to another struct");
	});

	addFact("static_set_test #5", function() {
		var _child = new ConstructorStaticSetChild("data");
		assert_equals(instanceof(_child), "ConstructorStaticSetChild", "#5.1 a child constructor's struct should be an instance of the child");
		assert_equals(instanceof(new ConstructorStaticSetProbe("data")), "ConstructorStaticSetProbe", "#5.2 the parent constructor's struct should still be an instance of the parent");
		var _loaded = json_parse("{}");
		static_set(_loaded, static_get(ConstructorStaticSetUnmadeChild));
		assert_equals(instanceof(_loaded), "ConstructorStaticSetUnmadeChild", "#5.3 a struct given the static of a child constructor not yet made with new should be an instance of that child");
		static_set(_loaded, static_get(_child));
		assert_equals(instanceof(_loaded), "ConstructorStaticSetChild", "#5.4 a struct given a child constructor's static should be an instance of the child");
		assert_equals(_loaded.get_child(), "child value", "#5.5 the struct should have the child static's methods");
	});

	addFact("static_set_test #6", function() {
		assert_true(constructor_static_chain_length(new ConstructorStaticSetChild("data"), 20) < 20, "#6.1 static_get up from a child constructor's struct should reach undefined");
		assert_true(constructor_static_chain_length(json_parse("{}"), 20) < 20, "#6.2 static_get up from a struct from json_parse should reach undefined");
		assert_true(constructor_static_chain_length({ a: 1 }, 20) < 20, "#6.3 static_get up from a struct literal should reach undefined");
	});

}
