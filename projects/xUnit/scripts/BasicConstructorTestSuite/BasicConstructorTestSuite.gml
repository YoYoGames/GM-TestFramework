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

function BasicConstructorTestSuite() : TestSuite() constructor {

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

}
