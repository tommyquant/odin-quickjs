package quickjs

import "core:c"
import "core:c/libc"

when ODIN_OS == .Windows do foreign import lib "quickjs.lib"

VERSION_MAJOR :: 0
VERSION_MINOR :: 10
VERSION_PATCH :: 1
VERSION_SUFFIX :: ""
DEFAULT_STACK_SIZE :: (1024 * 1024)

Runtime :: struct {}
Context :: struct {}
Object :: struct {}
Class :: struct {}
ClassID :: u32
Atom :: u32
ATOM_NULL :: 0

ValueTag :: enum c.int64_t {
	FIRST             = -9, /* first negative tag */
	BIG_INT           = -9,
	SYMBOL            = -8,
	STRING            = -7,
	MODULE            = -3, /* used internally */
	FUNCTION_BYTECODE = -2, /* used internally */
	OBJECT            = -1,
	INT               = 0,
	BOOL              = 1,
	NULL              = 2,
	UNDEFINED         = 3,
	UNINITIALIZED     = 4,
	CATCH_OFFSET      = 5,
	EXCEPTION         = 6,
	SHORT_BIG_INT     = 7,
	FLOAT64           = 8,
}

ValueUnion :: struct #raw_union {
	int32:         i32,
	float64:       f64,
	ptr:           rawptr,
	short_big_int: i32,
}

Value :: struct {
	u:   ValueUnion,
	tag: ValueTag,
}

// The original C versions of these were #defines that made new structs.
// Since Odin doesn't support macros, we use regular procs instead.

MakeNaN :: proc() -> Value {
	return {u = {float64 = libc.NAN}, tag = .FLOAT64}
}

MakeNull :: proc() -> Value {
	return {u = {int32 = 0}, tag = .NULL}
}

MakeUndefined :: proc() -> Value {
	return {u = {int32 = 0}, tag = .UNDEFINED}
}

MakeBoolean :: proc(boolean: bool) -> Value {
	return {u = {int32 = i32(boolean)}, tag = .BOOL}
}

MakeException :: proc() -> Value {
	return {u = {int32 = 0}, tag = .EXCEPTION}
}

MakeUninitialized :: proc() -> Value {
	return {u = {int32 = 0}, tag = .UNINITIALIZED}
}

/* flags for object properties */
PropertyFlag :: enum c.int {
	CONFIGURABLE     = 0,
	WRITABLE         = 1,
	ENUMERABLE       = 2,
	LENGTH           = 3, /* used internally in Arrays */
	GETSET           = 4,

	/* flags for JS_DefineProperty */
	HAS_SHIFT        = 3,
	HAS_CONFIGURABLE = 8,
	HAS_WRITABLE     = 9,
	HAS_ENUMERABLE   = 10,
	HAS_GET          = 11,
	HAS_SET          = 12,
	HAS_VALUE        = 13,
	/* throw an exception if false would be returned (JS_DefineProperty/JS_SetProperty) */
	THROW            = 14,
	/* throw an exception if false would be returned in strict mode (JS_SetProperty) */
	THROW_STRICT     = 15,
}
PropertyFlags :: distinct bit_set[PropertyFlag;c.int]

EvalFlag :: enum c.int {
	TYPE_GLOBAL            = (0 << 0), /* global code (default) */
	TYPE_MODULE            = (1 << 0), /* module code */
	TYPE_DIRECT            = (2 << 0), /* direct call (internal use) */
	TYPE_INDIRECT          = (3 << 0), /* indirect call (internal use) */
	TYPE_MASK              = (3 << 0),
	FLAG_STRICT            = (1 << 3), /* force 'strict' mode */
	FLAG_UNUSED            = (1 << 4), /* unused */
	/* compile but do not run. The result is an object with a
		JS_TAG_FUNCTION_BYTECODE or JS_TAG_MODULE tag. It can be executed
		with JS_EvalFunction(). */
	FLAG_COMPILE_ONLY      = (1 << 5),
	/* don't include the stack frames before this eval in the Error() backtraces */
	FLAG_BACKTRACE_BARRIER = (1 << 6),
	/* allow top-level await in normal script. JS_Eval() returns a
		promise. Only allowed with TYPE_GLOBAL */
	FLAG_ASYNC             = (1 << 7),
}
JS_EVAL_OPTIONS_VERSION :: 1
EvalOptions :: struct {
	version:    c.int,
	eval_flags: EvalFlag,
	filename:   cstring,
	line_num:   c.int,
}

CFunction :: proc "c" (ctx: ^Context, this_val: Value, argc: c.int, argv: ^Value) -> Value
CFunctionMagic :: proc "c" (
	ctx: ^Context,
	this_val: Value,
	argc: c.int,
	argv: ^Value,
	magic: c.int,
) -> Value
CFunctionData :: proc "c" (
	ctx: ^Context,
	this_val: Value,
	argc: c.int,
	argv: ^Value,
	magic: c.int,
	func_data: ^Value,
) -> Value

MallocFunctions :: struct {
	js_calloc:             proc "c" (opaque: rawptr, count: c.size_t, size: c.size_t) -> rawptr,
	js_malloc:             proc "c" (opaque: rawptr, size: c.size_t) -> rawptr,
	js_free:               proc "c" (opaque: rawptr, ptr: rawptr),
	js_realloc:            proc "c" (opaque: rawptr, ptr: rawptr, size: c.size_t) -> rawptr,
	js_malloc_usable_size: proc "c" (ptr: rawptr) -> c.size_t,
}

// Debug trace system: the debug output will be produced to the dump stream (currently
// stdout) if dumps are enabled and JS_SetDumpFlags is invoked with the corresponding
// bit set.
DumpFlag :: enum c.uint64_t {
	BYTECODE_FINAL   = 0, /* dump pass 3 final byte code */
	BYTECODE_PASS2   = 1, /* dump pass 2 code */
	BYTECODE_PASS1   = 2, /* dump pass 1 code */
	BYTECODE_HEX     = 4, /* dump bytecode in hex */
	BYTECODE_PC2LINE = 5, /* dump line number table */
	BYTECODE_STACK   = 6, /* dump compute_stack_size */
	BYTECODE_STEP    = 7, /* dump executed bytecode */
	READ_OBJECT      = 8, /* dump the marshalled objects at load time */
	FREE             = 9, /* dump every object free */
	GC               = 10, /* dump the occurrence of the automatic GC */
	GC_FREE          = 11, /* dump objects freed by the GC */
	MODULE_RESOLVE   = 12, /* dump module resolution steps */
	PROMISE          = 13, /* dump promise steps */
	LEAKS            = 14, /* dump leaked objects and strings in JS_FreeRuntime */
	ATOM_LEAKS       = 15, /* dump leaked atoms in JS_FreeRuntime */
	MEM              = 16, /* dump memory usage in JS_FreeRuntime */
	OBJECTS          = 17, /* dump objects in JS_FreeRuntime */
	ATOMS            = 18, /* dump atoms in JS_FreeRuntime */
	SHAPES           = 19, /* dump shapes in JS_FreeRuntime */
}
DumpFlags :: distinct bit_set[DumpFlag;c.uint64_t]

// Finalizers run in LIFO order at the very end of JS_FreeRuntime.
// Intended for cleanup of associated resources; the runtime itself
// is no longer usable.
RuntimeFinalizer :: proc "c" (rt: ^Runtime, arg: rawptr)

GCObjectHeader :: struct {}
MarkFunc :: proc "c" (rt: ^Runtime, gp: ^GCObjectHeader)

MemoryUsage :: struct {
	malloc_size, malloc_limit, memory_used_size:    i64,
	malloc_count:                                   i64,
	memory_used_count:                              i64,
	atom_count, atom_size:                          i64,
	str_count, str_size:                            i64,
	obj_count, obj_size:                            i64,
	prop_count, prop_size:                          i64,
	shape_count, shape_size:                        i64,
	js_func_count, js_func_size, js_func_code_size: i64,
	js_func_pc2line_count, js_func_pc2line_size:    i64,
	c_func_count, array_count:                      i64,
	fast_array_count, fast_array_elements:          i64,
	binary_object_count, binary_object_size:        i64,
}

/* object class support */
PropertyEnum :: struct {
	is_enumerable: bool,
	atom:          Atom,
}

PropertyDescriptor :: struct {
	flags:  PropertyFlags,
	value:  Value,
	getter: Value,
	setter: Value,
}

ClassExoticMethods :: struct {
	/* Return -1 if exception (can only happen in case of Proxy object),
	false if the property does not exists, true if it exists. If 1 is
	returned, the property descriptor 'desc' is filled if != NULL. */
	get_own_property:      
	proc "c" (ctx: ^Context, desc: ^PropertyDescriptor, obj: Value, prop: Atom) -> c.int,
	/* '*ptab' should hold the '*plen' property keys. Return 0 if OK,
	-1 if exception. The 'is_enumerable' field is ignored.
	*/
	get_own_property_names:
	proc "c" (ctx: ^Context, ptab: ^^PropertyEnum, plen: ^u32, obj: Value) -> c.int,
	/* return < 0 if exception, or true/false */
	delete_property:       
	proc "c" (ctx: ^Context, obj: Value, prop: Atom) -> c.int,
	/* return < 0 if exception or true/false */
	define_own_property:   
	proc "c" (
		ctx: ^Context,
		this_obj: Value,
		prop: Atom,
		val: Value,
		getter: Value,
		setter: Value,
		flags: PropertyFlags,
	) -> c.int,
	/* The following methods can be emulated with the previous ones,
	so they are usually not needed */
	/* return < 0 if exception or true/false */
	has_property:          
	proc "c" (ctx: ^Context, obj: Value, atom: Atom) -> c.int,
	get_property:          
	proc "c" (ctx: ^Context, obj: Value, atom: Atom, receiver: Value) -> Value,
	/* return < 0 if exception or true/false */
	set_property:          
	proc "c" (
		ctx: ^Context,
		obj: Value,
		atom: Atom,
		value: Value,
		receiver: Value,
		flags: PropertyFlags,
	) -> c.int,
}

ClassFinalizer :: proc "c" (rt: ^Runtime, val: Value)
ClassGCMark :: proc "c" (rt: ^Runtime, val: Value, mark_func: MarkFunc)
CALL_FLAG_CONSTRUCTOR :: (1 << 0)
ClassCall :: proc "c" (
	ctx: ^Context,
	func_obj: Value,
	this_val: Value,
	argc: c.int,
	argv: ^Value,
	flags: c.int,
) -> Value

ClassDef :: struct {
	class_name: cstring, /* pure ASCII only! */
	finalizer:  ClassFinalizer,
	gc_mark:    ClassGCMark,
	/* if call != NULL, the object is a function. If (flags &
	JS_CALL_FLAG_CONSTRUCTOR) != 0, the function is called as a
	constructor. In this case, 'this_val' is new.target. A
	constructor call only happens if the object constructor bit is
	set (see JS_SetConstructorBit()). */
	call:       ClassCall,
	exotic:     ^ClassExoticMethods,
}

JS_INVALID_CLASS_ID :: 0

GetPropertyNameFlag :: enum c.int {
	JS_GPN_STRING_MASK  = 0,
	JS_GPN_SYMBOL_MASK  = 1,
	JS_GPN_PRIVATE_MASK = 2,
	/* only include the enumerable properties */
	JS_GPN_ENUM_ONLY    = 4,
	/* set theJSPropertyEnum.is_enumerable field */
	JS_GPN_SET_ENUM     = 5,
}
GetPropertyNameFlags :: distinct bit_set[GetPropertyNameFlag;c.int]

FreeArrayBufferDataFunc :: proc "c" (rt: ^Runtime, opaque: rawptr, ptr: rawptr)

TypedArrayEnum :: enum c.int {
	UINT8C,
	INT8,
	UINT8,
	INT16,
	UINT16,
	INT32,
	UINT32,
	BIG_INT64,
	BIG_UINT64,
	FLOAT16,
	FLOAT32,
	FLOAT64,
}

SharedArrayBufferFunctions :: struct {
	sab_alloc:  proc "c" (opaque: rawptr, size: c.size_t) -> rawptr,
	sab_free:   proc "c" (opaque: rawptr, ptr: rawptr),
	sab_dup:    proc "c" (opaque: rawptr, ptr: rawptr),
	sab_opaque: rawptr,
}

PromiseStateEnum :: enum c.int {
	PENDING,
	FULFILLED,
	REJECTED,
}

PromiseHookType :: enum c.int {
	INIT, // emitted when a new promise is created
	BEFORE, // runs right before promise.then is invoked
	AFTER, // runs right after promise.then is invoked
	RESOLVE, // not emitted for rejected promises
}

// parent_promise is only passed in when type == JS_PROMISE_HOOK_INIT and
// is then either a promise object or JS_UNDEFINED if the new promise does
// not have a parent promise; only promises created with promise.then have
// a parent promise
PromiseHook :: proc "c" (
	ctx: ^Context,
	type: PromiseHookType,
	promise: Value,
	parent_promise: Value,
	opaque: rawptr,
)

/* is_handled = true means that the rejection is handled */
HostPromiseRejectionTracker :: proc "c" (
	ctx: ^Context,
	promise: Value,
	reason: Value,
	is_handled: bool,
	opaque: rawptr,
)

/* return != 0 if the JS code needs to be interrupted */
InterruptHandler :: proc "c" (rt: ^Runtime, opaque: rawptr) -> c.int

ModuleDef :: struct {}

/* return the module specifier (allocated with js_malloc()) or NULL if
exception */
ModuleNormalizeFunc :: proc "c" (
	ctx: ^Context,
	module_base_name: cstring,
	module_name: cstring,
	opaque: rawptr,
) -> cstring
ModuleLoaderFunc :: proc "c" (ctx: ^Context, module_name: cstring, opaque: rawptr) -> ^ModuleDef

/* JS Job support */
JobFunc :: proc "c" (ctx: ^Context, argc: c.int, argv: ^Value) -> Value

/* Structure to retrieve (de)serialized SharedArrayBuffer objects. */
SABTab :: struct {
	tab: ^^u8,
	len: c.size_t,
}

/* Object Writer/Reader (currently only used to handle precompiled code) */
WriteObjectFlag :: enum c.int {
	BYTECODE     = 0, /* allow function/module */
	SAB          = 2, /* allow SharedArrayBuffer */
	REFERENCE    = 3, /* allow object references to encode arbitrary object graph */
	STRIP_SOURCE = 4, /* do not write source code information */
	STRIP_DEBUG  = 5, /* do not write debug information */
}
WriteObjectFlags :: distinct bit_set[WriteObjectFlag;c.int]
ReadObjectFlag :: enum c.int {
	BYTECODE  = 0, /* allow function/module */
	SAB       = 2, /* allow SharedArrayBuffer */
	REFERENCE = 3, /* allow object references */
}
ReadObjectFlags :: distinct bit_set[ReadObjectFlag;c.int]

/* C function definition */
CFunctionEnum :: enum c.int {
	generic,
	generic_magic,
	constructor,
	constructor_magic,
	constructor_or_func,
	constructor_or_func_magic,
	f_f,
	f_f_f,
	getter,
	setter,
	getter_magic,
	setter_magic,
	iterator_next,
}

CFunctionType :: struct #raw_union {
	generic:             CFunction,
	generic_magic:       proc "c" (
		ctx: ^Context,
		this_val: Value,
		argc: c.int,
		argv: ^Value,
		magic: c.int,
	) -> Value,
	constructor:         CFunction,
	constructor_magic:   proc "c" (
		ctx: ^Context,
		new_target: Value,
		argc: c.int,
		argv: ^Value,
		magic: c.int,
	) -> Value,
	constructor_or_func: CFunction,
	f_f:                 proc "c" (_: f64) -> f64,
	f_f_f:               proc "c" (_: f64, _: f64) -> f64,
	getter:              proc "c" (ctx: ^Context, this_val: Value) -> Value,
	setter:              proc "c" (ctx: ^Context, this_val: Value, val: Value) -> Value,
	getter_magic:        proc "c" (ctx: ^Context, this_val: Value, magic: c.int) -> Value,
	setter_magic:        proc "c" (
		ctx: ^Context,
		this_val: Value,
		val: Value,
		magic: c.int,
	) -> Value,
	iterator_next:       proc "c" (
		ctx: ^Context,
		this_val: Value,
		argc: c.int,
		argv: ^Value,
		pdone: ^c.int,
		magic: c.int,
	) -> Value,
}

/* C property definition */
CFunctionListEntry :: struct {
	name:       cstring, /* pure ASCII or UTF-8 encoded */
	// TODO: Change this type to PropertyFlags but need to figure out
	// how to split PropertyFlags into its enum and bit_set sections.
	// prop_flags (presumably) only uses the enum section which fits
	// into a u8.
	prop_flags: u8,
	def_type:   PropertyType,
	magic:      i16,
	u:          struct #raw_union {
		func:      struct {
			length: u8,
			cproto: u8,
			cfunc:  CFunctionType,
		},
		getset:    struct {
			get: CFunctionType,
			set: CFunctionType,
		},
		alias:     struct {
			name: cstring,
			base: c.int,
		},
		prop_list: struct {
			tab: ^CFunctionListEntry,
			len: c.int,
		},
		str:       cstring, /* pure ASCII or UTF-8 encoded */
		i32:       i32,
		i64:       i64,
		u64:       u64,
		f64:       f64,
	},
}

PropertyType :: enum u8 {
	CFUNC          = 0,
	CGETSET        = 1,
	CGETSET_MAGIC  = 2,
	PROP_STRING    = 3,
	PROP_INT32     = 4,
	PROP_INT64     = 5,
	PROP_DOUBLE    = 6,
	PROP_UNDEFINED = 7,
	OBJECT         = 8,
	ALIAS          = 9,
}

/* C module definition */
ModuleInitFunc :: proc "c" (ctx: ^Context, m: ^ModuleDef) -> c.int

// quickjs.h bindings
@(default_calling_convention = "c", link_prefix = "JS_")
foreign lib {
	NewRuntime :: proc() -> ^Runtime ---
	/* info lifetime must exceed that of rt */
	SetRuntimeInfo :: proc(rt: ^Runtime, info: cstring) ---
	/* use 0 to disable memory limit */
	SetMemoryLimit :: proc(rt: ^Runtime, limit: c.size_t) ---
	SetDumpFlags :: proc(rt: ^Runtime, flags: DumpFlags) ---
	GetDumpFlags :: proc(rt: ^Runtime) -> DumpFlags ---
	GetGCThreshold :: proc(rt: ^Runtime) -> c.size_t ---
	SetGCThreshold :: proc(rt: ^Runtime, gc_threshold: c.size_t) ---
	/* use 0 to disable maximum stack size check */
	SetMaxStackSize :: proc(rt: ^Runtime, stack_size: c.size_t) ---
	/* should be called when changing thread to update the stack top value
	used to check stack overflow. */
	UpdateStackTop :: proc(rt: ^Runtime) ---
	NewRuntime2 :: proc(mf: ^MallocFunctions, opaque: rawptr) -> ^Runtime ---
	FreeRuntime :: proc(rt: ^Runtime) ---
	GetRuntimeOpaque :: proc(rt: ^Runtime) -> rawptr ---
	SetRuntimeOpaque :: proc(rt: ^Runtime, opaque: rawptr) ---
	AddRuntimeFinalizer :: proc(rt: ^Runtime, finalizer: RuntimeFinalizer, arg: rawptr) -> c.int ---
	MarkValue :: proc(rt: ^Runtime, val: Value, mark_func: MarkFunc) ---
	RunGC :: proc(rt: ^Runtime) ---
	IsLiveObject :: proc(rt: ^Runtime, obj: Value) -> bool ---
	NewContext :: proc(rt: ^Runtime) -> ^Context ---
	FreeContext :: proc(s: ^Context) ---
	DupContext :: proc(ctx: ^Context) -> ^Context ---
	GetContextOpaque :: proc(ctx: ^Context) -> rawptr ---
	SetContextOpaque :: proc(ctx: ^Context, opaque: rawptr) ---
	GetRuntime :: proc(ctx: ^Context) -> ^Runtime ---
	SetClassProto :: proc(ctx: ^Context, class_id: ClassID, obj: Value) ---
	GetClassProto :: proc(ctx: ^Context, class_id: ClassID) -> Value ---
	GetFunctionProto :: proc(ctx: ^Context) -> Value ---
	/* the following functions are used to select the intrinsic object to
	save memory */
	NewContextRaw :: proc(rt: ^Runtime) -> ^Context ---
	AddIntrinsicBaseObjects :: proc(ctx: ^Context) ---
	AddIntrinsicDate :: proc(ctx: ^Context) ---
	AddIntrinsicEval :: proc(ctx: ^Context) ---
	AddIntrinsicRegExpCompiler :: proc(ctx: ^Context) ---
	AddIntrinsicRegExp :: proc(ctx: ^Context) ---
	AddIntrinsicJSON :: proc(ctx: ^Context) ---
	AddIntrinsicProxy :: proc(ctx: ^Context) ---
	AddIntrinsicMapSet :: proc(ctx: ^Context) ---
	AddIntrinsicTypedArrays :: proc(ctx: ^Context) ---
	AddIntrinsicPromise :: proc(ctx: ^Context) ---
	AddIntrinsicBigInt :: proc(ctx: ^Context) ---
	AddIntrinsicWeakRef :: proc(ctx: ^Context) ---
	AddPerformance :: proc(ctx: ^Context) ---
	AddIntrinsicDOMException :: proc(ctx: ^Context) ---
	/* for equality comparisons and sameness */
	IsEqual :: proc(ctx: ^Context, op1: Value, op2: Value) -> c.int ---
	IsStrictEqual :: proc(ctx: ^Context, op1: Value, op2: Value) -> bool ---
	IsSameValue :: proc(ctx: ^Context, op1: Value, op2: Value) -> bool ---
	/* Similar to same-value equality, but +0 and -0 are considered equal. */
	IsSameValueZero :: proc(ctx: ^Context, op1: Value, op2: Value) -> bool ---
	ComputeMemoryUsage :: proc(rt: ^Runtime, s: ^MemoryUsage) ---
	DumpMemoryUsage :: proc(fp: ^libc.FILE, s: ^MemoryUsage, rt: ^Runtime) ---
	NewAtomLen :: proc(ctx: ^Context, str: cstring, len: c.size_t) -> Atom ---
	NewAtom :: proc(ctx: ^Context, str: cstring) -> Atom ---
	NewAtomUInt32 :: proc(ctx: ^Context, n: u32) -> Atom ---
	DupAtom :: proc(ctx: ^Context, v: Atom) -> Atom ---
	FreeAtom :: proc(ctx: ^Context, v: Atom) ---
	FreeAtomRT :: proc(rt: ^Runtime, v: Atom) ---
	AtomToValue :: proc(ctx: ^Context, atom: Atom) -> Value ---
	AtomToString :: proc(ctx: ^Context, atom: Atom) -> Value ---
	AtomToCStringLen :: proc(ctx: ^Context, plen: ^c.size_t, atom: Atom) -> cstring ---
	ValueToAtom :: proc(ctx: ^Context, val: Value) -> Atom ---
	NewClassID :: proc(rt: ^Runtime, pclass_id: ^ClassID) -> ClassID ---
	/* Returns the class ID if `v` is an object, otherwise returns JS_INVALID_CLASS_ID. */
	GetClassID :: proc(v: Value) -> ClassID ---
	NewClass :: proc(rt: ^Runtime, class_id: ClassID, class_def: ^ClassDef) -> c.int ---
	IsRegisteredClass :: proc(rt: ^Runtime, class_id: ClassID) -> bool ---
	NewNumber :: proc(ctx: ^Context, d: f64) -> Value ---
	NewBigInt64 :: proc(ctx: ^Context, v: i64) -> Value ---
	NewBigUint64 :: proc(ctx: ^Context, v: u64) -> Value ---
	Throw :: proc(ctx: ^Context, obj: Value) -> Value ---
	GetException :: proc(ctx: ^Context) -> Value ---
	HasException :: proc(ctx: ^Context) -> bool ---
	IsError :: proc(ctx: ^Context, val: Value) -> bool ---
	IsUncatchableError :: proc(ctx: ^Context, val: Value) -> bool ---
	SetUncatchableError :: proc(ctx: ^Context, val: Value) ---
	ClearUncatchableError :: proc(ctx: ^Context, val: Value) ---
	// Shorthand for:
	//  JSValue exc = JS_GetException(ctx);
	//  JS_ClearUncatchableError(ctx, exc);
	//  JS_Throw(ctx, exc);
	ResetUncatchableError :: proc(ctx: ^Context) ---
	NewError :: proc(ctx: ^Context) -> Value ---
	NewInternalError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	NewPlainError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	NewRangeError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	NewReferenceError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	NewSyntaxError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	NewTypeError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowInternalError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowPlainError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowRangeError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowReferenceError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowSyntaxError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowTypeError :: proc(ctx: ^Context, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowDOMException :: proc(ctx: ^Context, name: cstring, fmt: cstring, #c_vararg _: ..any) -> Value ---
	ThrowOutOfMemory :: proc(ctx: ^Context) -> Value ---
	FreeValue :: proc(ctx: ^Context, v: Value) ---
	FreeValueRT :: proc(rt: ^Runtime, v: Value) ---
	DupValue :: proc(ctx: ^Context, v: Value) -> Value ---
	DupValueRT :: proc(rt: ^Runtime, v: Value) -> Value ---
	/* return -1 for JS_EXCEPTION */
	ToBool :: proc(ctx: ^Context, val: Value) -> c.int ---
	ToNumber :: proc(ctx: ^Context, val: Value) -> Value ---
	ToInt32 :: proc(ctx: ^Context, pres: ^i32, val: Value) -> c.int ---
	ToInt64 :: proc(ctx: ^Context, pres: ^i64, val: Value) -> c.int ---
	ToIndex :: proc(ctx: ^Context, plen: ^u64, val: Value) -> c.int ---
	ToFloat64 :: proc(ctx: ^Context, pres: ^f64, val: Value) -> c.int ---
	/* return an exception if 'val' is a Number */
	ToBigInt64 :: proc(ctx: ^Context, pres: ^i64, val: Value) -> c.int ---
	ToBigUint64 :: proc(ctx: ^Context, pres: ^u64, val: Value) -> c.int ---
	/* same as JS_ToInt64() but allow BigInt */
	ToInt64Ext :: proc(ctx: ^Context, pres: ^i64, val: Value) -> c.int ---
	NewStringLen :: proc(ctx: ^Context, str1: cstring, len1: c.size_t) -> Value ---
	// makes a copy of the input; does not check if the input is valid UTF-16,
	// that is the responsibility of the caller
	NewTwoByteString :: proc(ctx: ^Context, buf: ^u16, len: c.size_t) -> Value ---
	NewAtomString :: proc(ctx: ^Context, str: cstring) -> Value ---
	ToString :: proc(ctx: ^Context, val: Value) -> Value ---
	ToPropertyKey :: proc(ctx: ^Context, val: Value) -> Value ---
	ToCStringLen2 :: proc(ctx: ^Context, plen: ^c.size_t, val1: Value, cesu8: bool) -> cstring ---
	FreeCString :: proc(ctx: ^Context, ptr: cstring) ---
	NewObjectProtoClass :: proc(ctx: ^Context, proto: Value, class_id: ClassID) -> Value ---
	NewObjectClass :: proc(ctx: ^Context, class_id: c.int) -> Value ---
	NewObjectProto :: proc(ctx: ^Context, proto: Value) -> Value ---
	NewObject :: proc(ctx: ^Context) -> Value ---
	// takes ownership of the values
	NewObjectFrom :: proc(ctx: ^Context, count: c.int, props: ^Atom, values: ^Value) -> Value ---
	// takes ownership of the values
	NewObjectFromStr :: proc(ctx: ^Context, count: c.int, props: [^]cstring, values: ^Value) -> Value ---
	ToObject :: proc(ctx: ^Context, val: Value) -> Value ---
	ToObjectString :: proc(ctx: ^Context, val: Value) -> Value ---
	IsFunction :: proc(ctx: ^Context, val: Value) -> bool ---
	IsConstructor :: proc(ctx: ^Context, val: Value) -> bool ---
	SetConstructorBit :: proc(ctx: ^Context, func_obj: Value, val: bool) -> bool ---
	IsRegExp :: proc(val: Value) -> bool ---
	IsMap :: proc(val: Value) -> bool ---
	IsSet :: proc(val: Value) -> bool ---
	IsWeakRef :: proc(val: Value) -> bool ---
	IsWeakSet :: proc(val: Value) -> bool ---
	IsWeakMap :: proc(val: Value) -> bool ---
	IsDataView :: proc(val: Value) -> bool ---
	NewArray :: proc(ctx: ^Context) -> Value ---
	// takes ownership of the values
	NewArrayFrom :: proc(ctx: ^Context, count: c.int, values: ^Value) -> Value ---
	// reader beware: JS_IsArray used to "punch" through proxies and check
	// if the target object is an array but it no longer does; use JS_IsProxy
	// and JS_GetProxyTarget instead, and remember that the target itself can
	// also be a proxy, ad infinitum
	IsArray :: proc(val: Value) -> bool ---
	IsProxy :: proc(val: Value) -> bool ---
	GetProxyTarget :: proc(ctx: ^Context, proxy: Value) -> Value ---
	GetProxyHandler :: proc(ctx: ^Context, proxy: Value) -> Value ---
	NewDate :: proc(ctx: ^Context, epoch_ms: f64) -> Value ---
	IsDate :: proc(v: Value) -> bool ---
	GetProperty :: proc(ctx: ^Context, this_obj: Value, prop: Atom) -> Value ---
	GetPropertyUint32 :: proc(ctx: ^Context, this_obj: Value, idx: u32) -> Value ---
	GetPropertyInt64 :: proc(ctx: ^Context, this_obj: Value, idx: i64) -> Value ---
	GetPropertyStr :: proc(ctx: ^Context, this_obj: Value, prop: cstring) -> Value ---
	SetProperty :: proc(ctx: ^Context, this_obj: Value, prop: Atom, val: Value) -> c.int ---
	SetPropertyUint32 :: proc(ctx: ^Context, this_obj: Value, idx: u32, val: Value) -> c.int ---
	SetPropertyInt64 :: proc(ctx: ^Context, this_obj: Value, idx: i64, val: Value) -> c.int ---
	SetPropertyStr :: proc(ctx: ^Context, this_obj: Value, prop: cstring, val: Value) -> c.int ---
	HasProperty :: proc(ctx: ^Context, this_obj: Value, prop: Atom) -> c.int ---
	IsExtensible :: proc(ctx: ^Context, obj: Value) -> c.int ---
	PreventExtensions :: proc(ctx: ^Context, obj: Value) -> c.int ---
	DeleteProperty :: proc(ctx: ^Context, obj: Value, prop: Atom, flags: PropertyFlags) -> c.int ---
	SetPrototype :: proc(ctx: ^Context, obj: Value, proto_val: Value) -> c.int ---
	GetPrototype :: proc(ctx: ^Context, val: Value) -> Value ---
	GetLength :: proc(ctx: ^Context, obj: Value, pres: ^i64) -> c.int ---
	SetLength :: proc(ctx: ^Context, obj: Value, len: i64) -> c.int ---
	SealObject :: proc(ctx: ^Context, obj: Value) -> c.int ---
	FreezeObject :: proc(ctx: ^Context, obj: Value) -> c.int ---
	GetOwnPropertyNames :: proc(ctx: ^Context, ptab: ^^PropertyEnum, plen: ^u32, obj: Value, flags: GetPropertyNameFlags) -> c.int ---
	GetOwnProperty :: proc(ctx: ^Context, desc: ^PropertyDescriptor, obj: Value, prop: Atom) -> c.int ---
	FreePropertyEnum :: proc(ctx: ^Context, tab: ^PropertyEnum, len: u32) ---
	Call :: proc(ctx: ^Context, func_obj: Value, this_obj: Value, argc: c.int, argv: ^Value) -> Value ---
	Invoke :: proc(ctx: ^Context, this_val: Value, atom: Atom, argc: c.int, argv: ^Value) -> Value ---
	CallConstructor :: proc(ctx: ^Context, func_obj: Value, argc: c.int, argv: ^Value) -> Value ---
	CallConstructor2 :: proc(ctx: ^Context, func_obj: Value, new_target: Value, argc: c.int, argv: ^Value) -> Value ---
	/* Try to detect if the input is a module. Returns true if parsing the input
	* as a module produces no syntax errors. It's a naive approach that is not
	* wholly infallible: non-strict classic scripts may _parse_ okay as a module
	* but not _execute_ as one (different runtime semantics.) Use with caution.
	* |input| can be either ASCII or UTF-8 encoded source code.
	* Returns false if QuickJS was built with -DQJS_DISABLE_PARSER.
	*/
	DetectModule :: proc(input: cstring, input_len: c.size_t) -> bool ---
	/* 'input' must be zero terminated i.e. input[input_len] = '\0'. */
	Eval :: proc(ctx: ^Context, input: cstring, input_len: c.size_t, filename: cstring, eval_flags: EvalFlag) -> Value ---
	Eval2 :: proc(ctx: ^Context, input: cstring, input_len: c.size_t, options: ^EvalOptions) -> Value ---
	EvalThis :: proc(ctx: ^Context, this_obj: Value, input: cstring, input_len: c.size_t, filename: cstring, eval_flags: EvalFlag) -> Value ---
	EvalThis2 :: proc(ctx: ^Context, this_obj: Value, input: cstring, input_len: c.size_t, options: ^EvalOptions) -> Value ---
	GetGlobalObject :: proc(ctx: ^Context) -> Value ---
	IsInstanceOf :: proc(ctx: ^Context, val: Value, obj: Value) -> c.int ---
	DefineProperty :: proc(ctx: ^Context, this_obj: Value, prop: Atom, val: Value, getter: Value, setter: Value, flags: PropertyFlags) -> c.int ---
	DefinePropertyValue :: proc(ctx: ^Context, this_obj: Value, prop: Atom, val: Value, flags: PropertyFlags) -> c.int ---
	DefinePropertyValueUint32 :: proc(ctx: ^Context, this_obj: Value, idx: u32, val: Value, flags: PropertyFlags) -> c.int ---
	DefinePropertyValueStr :: proc(ctx: ^Context, this_obj: Value, prop: cstring, val: Value, flags: PropertyFlags) -> c.int ---
	DefinePropertyGetSet :: proc(ctx: ^Context, this_obj: Value, prop: Atom, getter: Value, setter: Value, flags: PropertyFlags) -> c.int ---
	/* Only supported for custom classes, returns 0 on success < 0 otherwise. */
	SetOpaque :: proc(obj: Value, opaque: rawptr) -> c.int ---
	GetOpaque :: proc(obj: Value, class_id: ClassID) -> rawptr ---
	GetOpaque2 :: proc(ctx: ^Context, obj: Value, class_id: ClassID) -> rawptr ---
	GetAnyOpaque :: proc(obj: Value, class_id: ^ClassID) -> rawptr ---
	/* 'buf' must be zero terminated i.e. buf[buf_len] = '\0'. */
	ParseJSON :: proc(ctx: ^Context, buf: cstring, buf_len: c.size_t, filename: cstring) -> Value ---
	JSONStringify :: proc(ctx: ^Context, obj: Value, replacer: Value, space0: Value) -> Value ---
	NewArrayBuffer :: proc(ctx: ^Context, buf: ^u8, len: c.size_t, free_func: FreeArrayBufferDataFunc, opaque: rawptr, is_shared: bool) -> Value ---
	NewArrayBufferCopy :: proc(ctx: ^Context, buf: ^u8, len: c.size_t) -> Value ---
	DetachArrayBuffer :: proc(ctx: ^Context, obj: Value) ---
	GetArrayBuffer :: proc(ctx: ^Context, psize: ^c.size_t, obj: Value) -> ^u8 ---
	IsArrayBuffer :: proc(obj: Value) -> bool ---
	GetUint8Array :: proc(ctx: ^Context, psize: ^c.size_t, obj: Value) -> ^u8 ---
	NewTypedArray :: proc(ctx: ^Context, argc: c.int, argv: ^Value, array_type: TypedArrayEnum) -> Value ---
	GetTypedArrayBuffer :: proc(ctx: ^Context, obj: Value, pbyte_offset: ^c.size_t, pbyte_length: ^c.size_t, pbytes_per_element: ^c.size_t) -> Value ---
	NewUint8Array :: proc(ctx: ^Context, buf: ^u8, len: c.size_t, free_func: FreeArrayBufferDataFunc, opaque: rawptr, is_shared: bool) -> Value ---
	/* returns -1 if not a typed array otherwise return a JSTypedArrayEnum value */
	GetTypedArrayType :: proc(obj: Value) -> c.int ---
	NewUint8ArrayCopy :: proc(ctx: ^Context, buf: ^u8, len: c.size_t) -> Value ---
	SetSharedArrayBufferFunctions :: proc(rt: ^Runtime, sf: ^SharedArrayBufferFunctions) ---
	NewPromiseCapability :: proc(ctx: ^Context, resolving_funcs: ^Value) -> Value ---
	PromiseState :: proc(ctx: ^Context, promise: Value) -> PromiseStateEnum ---
	PromiseResult :: proc(ctx: ^Context, promise: Value) -> Value ---
	IsPromise :: proc(val: Value) -> bool ---
	NewSymbol :: proc(ctx: ^Context, description: cstring, is_global: bool) -> Value ---
	SetPromiseHook :: proc(rt: ^Runtime, promise_hook: PromiseHook, opaque: rawptr) ---
	SetHostPromiseRejectionTracker :: proc(rt: ^Runtime, cb: HostPromiseRejectionTracker, opaque: rawptr) ---
	SetInterruptHandler :: proc(rt: ^Runtime, cb: InterruptHandler, opaque: rawptr) ---
	/* if can_block is true, Atomics.wait() can be used */
	SetCanBlock :: proc(rt: ^Runtime, can_block: bool) ---
	/* set the [IsHTMLDDA] internal slot */
	SetIsHTMLDDA :: proc(ctx: ^Context, obj: Value) ---
	/* module_normalize = NULL is allowed and invokes the default module
	filename normalizer */
	SetModuleLoaderFunc :: proc(rt: ^Runtime, module_normalize: ModuleNormalizeFunc, module_loader: ModuleLoaderFunc, opaque: rawptr) ---
	/* return the import.meta object of a module */
	GetImportMeta :: proc(ctx: ^Context, m: ^ModuleDef) -> Value ---
	GetModuleName :: proc(ctx: ^Context, m: ^ModuleDef) -> Atom ---
	GetModuleNamespace :: proc(ctx: ^Context, m: ^ModuleDef) -> Value ---
	EnqueueJob :: proc(ctx: ^Context, job_func: JobFunc, argc: c.int, argv: ^Value) -> c.int ---
	IsJobPending :: proc(rt: ^Runtime) -> bool ---
	ExecutePendingJob :: proc(rt: ^Runtime, pctx: ^^Context) -> c.int ---
	WriteObject :: proc(ctx: ^Context, psize: ^c.size_t, obj: Value, flags: WriteObjectFlags) -> ^u8 ---
	WriteObject2 :: proc(ctx: ^Context, psize: ^c.size_t, obj: Value, flags: WriteObjectFlags, psab_tab: ^SABTab) -> ^u8 ---
	ReadObject :: proc(ctx: ^Context, buf: ^u8, buf_len: c.size_t, flags: ReadObjectFlags) -> Value ---
	ReadObject2 :: proc(ctx: ^Context, buf: ^u8, buf_len: c.size_t, flags: ReadObjectFlags, psab_tab: ^SABTab) -> Value ---
	/* instantiate and evaluate a bytecode function. Only used when
	reading a script or module with JS_ReadObject() */
	EvalFunction :: proc(ctx: ^Context, fun_obj: Value) -> Value ---
	/* load the dependencies of the module 'obj'. Useful when JS_ReadObject()
	returns a module. */
	ResolveModule :: proc(ctx: ^Context, obj: Value) -> c.int ---
	/* only exported for os.Worker() */
	GetScriptOrModuleName :: proc(ctx: ^Context, n_stack_levels: c.int) -> Atom ---
	/* only exported for os.Worker() */
	LoadModule :: proc(ctx: ^Context, basename: cstring, filename: cstring) -> Value ---
	NewCFunction2 :: proc(ctx: ^Context, func: CFunction, name: cstring, length: c.int, cproto: CFunctionEnum, magic: c.int) -> Value ---
	NewCFunction3 :: proc(ctx: ^Context, func: CFunction, name: cstring, length: c.int, cproto: CFunctionEnum, magic: c.int, proto_val: Value) -> Value ---
	NewCFunctionData :: proc(ctx: ^Context, func: CFunctionData, length: c.int, magic: c.int, data_len: c.int, data: ^Value) -> Value ---
	SetConstructor :: proc(ctx: ^Context, func_obj: Value, proto: Value) ---
	SetPropertyFunctionList :: proc(ctx: ^Context, obj: Value, tab: ^CFunctionListEntry, len: c.int) -> c.int ---
	NewCModule :: proc(ctx: ^Context, name_str: cstring, func: ModuleInitFunc) -> ^ModuleDef ---
	/* can only be called before the module is instantiated */
	AddModuleExport :: proc(ctx: ^Context, m: ^ModuleDef, name_str: cstring) -> c.int ---
	AddModuleExportList :: proc(ctx: ^Context, m: ^ModuleDef, tab: ^CFunctionListEntry, len: c.int) -> c.int ---
	/* can only be called after the module is instantiated */
	SetModuleExport :: proc(ctx: ^Context, m: ^ModuleDef, export_name: cstring, val: Value) -> c.int ---
	SetModuleExportList :: proc(ctx: ^Context, m: ^ModuleDef, tab: ^CFunctionListEntry, len: c.int) -> c.int ---
	GetVersion :: proc() -> cstring ---
	/* Integration point for quickjs-libc.c, not for public use. */
	js_std_cmd :: proc(cmd: c.int, #c_vararg _: ..any) -> c.uintptr_t ---
}

// quickjs.h bindings. These use a lowercase "js_" prefix.
@(default_calling_convention = "c", link_prefix = "js_")
foreign lib {
	/* Only used for running 262 tests. TODO(saghul) add build time flag. */
	string_codePointRange :: proc(ctx: ^Context, this_val: Value, argc: c.int, argv: ^Value) -> Value ---
	calloc_rt :: proc(rt: ^Runtime, count: c.size_t, size: c.size_t) -> rawptr ---
	malloc_rt :: proc(rt: ^Runtime, size: c.size_t) -> rawptr ---
	free_rt :: proc(rt: ^Runtime, ptr: rawptr) ---
	realloc_rt :: proc(rt: ^Runtime, ptr: rawptr, size: c.size_t) -> rawptr ---
	malloc_usable_size_rt :: proc(rt: ^Runtime, ptr: rawptr) -> c.size_t ---
	mallocz_rt :: proc(rt: ^Runtime, size: c.size_t) -> rawptr ---
	calloc :: proc(ctx: ^Context, count: c.size_t, size: c.size_t) -> rawptr ---
	malloc :: proc(ctx: ^Context, size: c.size_t) -> rawptr ---
	free :: proc(ctx: ^Context, ptr: rawptr) ---
	realloc :: proc(ctx: ^Context, ptr: rawptr, size: c.size_t) -> rawptr ---
	malloc_usable_size :: proc(ctx: ^Context, ptr: rawptr) -> c.size_t ---
	realloc2 :: proc(ctx: ^Context, ptr: rawptr, size: c.size_t, pslack: ^c.size_t) -> rawptr ---
	mallocz :: proc(ctx: ^Context, size: c.size_t) -> rawptr ---
	strdup :: proc(ctx: ^Context, str: cstring) -> cstring ---
	strndup :: proc(ctx: ^Context, s: cstring, n: c.size_t) -> cstring ---
}

// quickjs-libc.h bindings
@(default_calling_convention = "c", link_prefix = "js_")
foreign lib {
	init_module_std :: proc(ctx: ^Context, module_name: cstring) -> ^ModuleDef ---
	init_module_os :: proc(ctx: ^Context, module_name: cstring) -> ^ModuleDef ---
	init_module_bjson :: proc(ctx: ^Context, module_name: cstring) -> ^ModuleDef ---
	std_add_helpers :: proc(ctx: ^Context, argc: c.int, argv: [^]cstring) ---
	std_loop :: proc(ctx: ^Context) -> c.int ---
	std_await :: proc(ctx: ^Context, obj: Value) -> Value ---
	std_init_handlers :: proc(rt: ^Runtime) ---
	std_free_handlers :: proc(rt: ^Runtime) ---
	std_dump_error :: proc(ctx: ^Context) ---
	load_file :: proc(ctx: ^Context, pbuf_len: ^c.size_t, filename: cstring) -> ^u8 ---
	module_set_import_meta :: proc(ctx: ^Context, func_val: Value, use_realpath: bool, is_main: bool) -> c.int ---
	module_loader :: proc(ctx: ^Context, module_name: cstring, opaque: rawptr) -> ^ModuleDef ---
	std_eval_binary :: proc(ctx: ^Context, buf: ^u8, buf_len: c.size_t, flags: EvalFlag) ---
	std_promise_rejection_tracker :: proc(ctx: ^Context, promise: Value, reason: Value, is_handled: bool, opaque: rawptr) ---
	std_set_worker_new_context_func :: proc(func: proc "c" (rt: ^Runtime) -> ^Context) ---
}

// Below this point are the inline functions not exported by quickjs.h
// TODO: Add all of the inline functions

IsNumber :: proc(v: Value) -> bool {
	return v.tag == .INT || v.tag == .FLOAT64
}

IsBigInt :: proc(v: Value) -> bool {
	return v.tag == .BIG_INT || v.tag == .SHORT_BIG_INT
}

IsBool :: proc(v: Value) -> bool {
	return v.tag == .BOOL
}

IsNull :: proc(v: Value) -> bool {
	return v.tag == .NULL
}

IsUndefined :: proc(v: Value) -> bool {
	return v.tag == .UNDEFINED
}

IsException :: proc(v: Value) -> bool {
	return v.tag == .EXCEPTION
}

IsUninitialized :: proc(v: Value) -> bool {
	return v.tag == .UNINITIALIZED
}

IsString :: proc(v: Value) -> bool {
	return v.tag == .STRING
}

IsSymbol :: proc(v: Value) -> bool {
	return v.tag == .SYMBOL
}

IsObject :: proc(v: Value) -> bool {
	return v.tag == .OBJECT
}

IsModule :: proc(v: Value) -> bool {
	return v.tag == .MODULE
}

ToCString :: proc(ctx: ^Context, val1: Value) -> cstring {
	return ToCStringLen2(ctx, nil, val1, false)
}
