.pragma library

// A small, safe expression language for number fields and for linking
// parameters. It has its own parser: nothing a user types is ever handed to
// JavaScript's eval or Function.
//
//   numbers      12  .5  1e-3
//   operators    + - * / % ^   < <= > >= == !=   && || !   cond ? a : b
//   functions    see FUNCTIONS below
//   constants    pi  tau  e  true  false
//   names        width, cube.width: resolved by the caller
//   units        5cm, 90deg: a number directly followed by a name multiplies
//                by that unit, constant or name (so 2pi works too)

//
// HOW IT WORKS, in three stages (the classic shape of an interpreter):
//   1. tokenize("2*width + 1") -> a flat list of tokens:
//        num 2, op *, id width, op +, num 1, end
//   2. parseTokens(tokens) -> an *abstract syntax tree* (AST) of nested arrays
//      that captures precedence (* before +):
//        ["bin", "+", ["bin", "*", ["num", 2], ["ref", "width"]], ["num", 1]]
//   3. run(ast, env) walks the tree and computes the number, asking
//      env.resolve("width") for the value of each name.
// Parsing once and running many times is what Quilt.Params does for linked
// parameters; compute() does all three at once for a number field.
//
// Node kinds in the AST: ["num", n], ["ref", name], ["unit", node, name],
// ["un", op, node], ["bin", op, a, b], ["call", fname, [args]],
// ["cond", c, a, b] (for c ? a : b).
//
// Named constants. true/false are 1/0: everything in this language is a number.
const CONSTANTS = { pi: Math.PI, tau: 2 * Math.PI, e: Math.E, "true": 1, "false": 0 };

// Built-in functions: name -> [number of arguments, implementation].
// -1 arguments means "one or more" (min, max). `d => d * Math.PI / 180` is
// an arrow function: it takes d and returns the expression after =>.
const FUNCTIONS = {
    abs: [1, Math.abs], sign: [1, Math.sign], sqrt: [1, Math.sqrt],
    round: [1, Math.round], floor: [1, Math.floor], ceil: [1, Math.ceil], trunc: [1, Math.trunc],
    exp: [1, Math.exp], ln: [1, Math.log], log: [1, Math.log10], log2: [1, Math.log2],
    sin: [1, Math.sin], cos: [1, Math.cos], tan: [1, Math.tan],
    asin: [1, Math.asin], acos: [1, Math.acos], atan: [1, Math.atan], atan2: [2, Math.atan2],
    rad: [1, d => d * Math.PI / 180], deg: [1, r => r * 180 / Math.PI],
    pow: [2, Math.pow], mod: [2, (a, b) => a - b * Math.floor(a / b)],
    min: [-1, Math.min], max: [-1, Math.max],
    clamp: [3, (x, lo, hi) => Math.min(hi, Math.max(lo, x))],
    lerp: [3, (a, b, t) => a + (b - a) * t],
    step: [2, (edge, x) => x < edge ? 0 : 1],
    smoothstep: [3, (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }],
    "if": [3, (c, a, b) => c ? a : b]
};

// Stops parsing or evaluation with a user-facing message. `throw` jumps out
// of every function in progress, up to the nearest `catch` (in parse() and
// evaluate()). The `expr: true` marks it as ours, not a programming error.
function fail(message) {
    throw { expr: true, message: message };
}

// table[key], but only the table's own entries: a name such as "toString"
// or "constructor" must not find what every JavaScript object inherits.
function own(table, key) {
    return table && Object.prototype.hasOwnProperty.call(table, key) ? table[key] : undefined;
}

// ---- tokens: { t: "num" | "id" | "unit" | "op" | "end", v }
//
// Splits text into tokens, left to right. A number immediately followed by
// a name (5cm, 2pi) gives a "num" then a "unit" token. Names may contain
// dots between parts (cube.width).

function tokenize(text) {
    const out = [];
    let i = 0;
    const n = text.length;
    // Small helper functions, defined as arrow functions inside tokenize.
    const isDigit = c => c >= "0" && c <= "9";
    const isAlpha = c => (c >= "a" && c <= "z") || (c >= "A" && c <= "Z") || c === "_";
    const readName = () => {
        const start = i;
        while (i < n && (isAlpha(text[i]) || isDigit(text[i])
                         || (text[i] === "." && i + 1 < n && isAlpha(text[i + 1]))))
            ++i;
        return text.slice(start, i);
    };
    while (i < n) {
        const c = text[i];
        if (c === " " || c === "\t" || c === "\n") {   // skip whitespace
            ++i;
        // A number: digits, an optional fraction, an optional exponent (1e-3).
        } else if (isDigit(c) || (c === "." && i + 1 < n && isDigit(text[i + 1]))) {
            const start = i;
            while (i < n && isDigit(text[i])) ++i;
            if (text[i] === ".") { ++i; while (i < n && isDigit(text[i])) ++i; }
            if ((text[i] === "e" || text[i] === "E")
                    && (isDigit(text[i + 1]) || ((text[i + 1] === "+" || text[i + 1] === "-") && isDigit(text[i + 2])))) {
                i += 2;
                while (i < n && isDigit(text[i])) ++i;
            }
            out.push({ t: "num", v: parseFloat(text.slice(start, i)) });
            if (i < n && isAlpha(text[i]))
                out.push({ t: "unit", v: readName() });
        } else if (isAlpha(c)) {
            out.push({ t: "id", v: readName() });
        } else {
            // An operator: two-character ones first (<=, &&, ...), ** as a synonym of ^.
            const two = text.slice(i, i + 2);
            if (["<=", ">=", "==", "!=", "&&", "||", "**"].indexOf(two) >= 0) {
                out.push({ t: "op", v: two === "**" ? "^" : two });
                i += 2;
            } else if ("+-*/%^()<>!?:,".indexOf(c) >= 0) {
                out.push({ t: "op", v: c });
                ++i;
            } else {
                fail("Unexpected '" + c + "'");
            }
        }
    }
    out.push({ t: "end" });
    return out;
}

// ---- parser: precedence climbing, producing nested arrays
//
// Each function below parses one level of the grammar and calls the next,
// tighter level for its operands, from loosest to tightest:
//     ternary   c ? a : b
//     binary    || && == != < <= > >= + - * / %   (by BINARY's precedence)
//     unary     -x  +x  !x
//     power     a ^ b
//     primary   numbers, names, function calls, ( ... )
//
// How tightly each binary operator binds: higher numbers bind tighter, so
// in 1 + 2 * 3 the * is grouped first.

const BINARY = {
    "||": 1, "&&": 2, "==": 3, "!=": 3, "<": 4, "<=": 4, ">": 4, ">=": 4,
    "+": 5, "-": 5, "*": 6, "/": 6, "%": 6
};

// `refs` collects every name the expression reads (Quilt.Params uses them
// to know which parameters an expression depends on).
function parseTokens(tokens, refs) {
    // `pos` is the index of the next unread token.
    let pos = 0;
    const peek = () => tokens[pos];
    const isOp = v => peek().t === "op" && peek().v === v;
    const expect = v => {
        if (!isOp(v))
            fail(peek().t === "end" ? "Missing '" + v + "'" : "Expected '" + v + "'");
        ++pos;
    };

    // A number (with an optional unit), a name, a function call, or ( ... ).
    function primary() {
        const tok = peek();
        if (tok.t === "num") {
            ++pos;
            let node = ["num", tok.v];
            if (peek().t === "unit") {
                node = ["unit", node, peek().v];
                ++pos;
            }
            return node;
        }
        if (tok.t === "id") {
            ++pos;
            if (isOp("(")) {
                ++pos;
                const args = [];
                if (!isOp(")")) {
                    // Arguments separated by commas. (`++pos` inside the condition skips the
                    // comma and is always truthy, so the loop continues.)
                    do {
                        args.push(ternary());
                    } while (isOp(",") && ++pos);
                }
                expect(")");
                const fn = own(FUNCTIONS, tok.v);
                if (!fn)
                    fail("Unknown function: " + tok.v);
                // Check the number of arguments against the table.
                if (fn[0] >= 0 ? args.length !== fn[0] : args.length === 0)
                    fail(tok.v + "() takes " + (fn[0] >= 0 ? fn[0] : "at least 1") + " argument" + (fn[0] === 1 ? "" : "s"));
                return ["call", tok.v, args];
            }
            if (own(CONSTANTS, tok.v) !== undefined)
                return ["num", CONSTANTS[tok.v]];
            // Any other name is a reference, resolved when the expression runs.
            if (refs.indexOf(tok.v) < 0)
                refs.push(tok.v);
            return ["ref", tok.v];
        }
        if (isOp("(")) {
            ++pos;
            const inner = ternary();
            expect(")");
            return inner;
        }
        if (tok.t === "end")
            fail("Incomplete expression");
        fail("Unexpected '" + tok.v + "'");
    }

    function power() {
        const base = primary();
        if (isOp("^")) {
            ++pos;
            return ["bin", "^", base, unary()];     // right-associative; -2^2 is -(2^2)
        }
        return base;
    }

    function unary() {
        if (isOp("-") || isOp("+") || isOp("!")) {
            const op = peek().v;
            ++pos;
            return ["un", op, unary()];
        }
        return power();
    }

    // Precedence climbing: parse a unary operand, then, while the next operator
    // binds at least as tightly as `minPrec`, take it and parse its right side
    // at one level tighter (which makes + and - group left to right).
    function binary(minPrec) {
        let left = unary();
        for (;;) {
            const tok = peek();
            const prec = tok.t === "op" ? BINARY[tok.v] : undefined;
            if (prec === undefined || prec < minPrec)
                return left;
            ++pos;
            left = ["bin", tok.v, left, binary(prec + 1)];
        }
    }

    function ternary() {
        const cond = binary(1);
        if (!isOp("?"))
            return cond;
        ++pos;
        const a = ternary();
        expect(":");
        return ["cond", cond, a, ternary()];
    }

    const ast = ternary();
    if (peek().t !== "end")
        fail(peek().t === "op" ? "Unexpected '" + peek().v + "'" : "Unexpected '" + String(peek().v) + "'");
    return ast;
}

// Parses `text`. Returns { ok, ast, refs, error }; refs are the names the
// expression reads. Never throws for bad user input: the error is returned.
function parse(text) {
    const refs = [];
    try {
        return { ok: true, ast: parseTokens(tokenize(String(text)), refs), refs: refs, error: "" };
    } catch (e) {
        if (e && e.expr)
            return { ok: false, ast: null, refs: refs, error: e.message };
        // Not ours (a real bug): let it propagate.
        throw e;
    }
}

// ---- evaluation
//
// Computes the value of an AST node, recursively. `env` is { resolve(name),
// units }: how names and units get their values.

function run(node, env) {
    switch (node[0]) {
    case "num":
        return node[1];
    case "ref": {
        const v = env.resolve ? env.resolve(node[1]) : undefined;
        if (v === undefined || v === null)
            fail("Unknown name: " + node[1]);
        return Number(v);
    }
    case "unit": {
        // A unit name is looked up in the field's unit table, then the constants,
        // then as an ordinary name, so 2pi and 3width also work.
        const name = node[2];
        let f = own(env.units, name);
        if (f === undefined)
            f = own(CONSTANTS, name);
        if (f === undefined && env.resolve)
            f = env.resolve(name);
        if (f === undefined || f === null)
            fail("Unknown unit: " + name);
        return run(node[1], env) * Number(f);
    }
    case "un": {
        const a = run(node[2], env);
        return node[1] === "-" ? -a : node[1] === "!" ? (a ? 0 : 1) : a;
    }
    case "bin": {
        const op = node[1];
        // && and || only evaluate the right side when it matters, like JavaScript.
        if (op === "&&")
            return run(node[2], env) && run(node[3], env) ? 1 : 0;
        if (op === "||")
            return run(node[2], env) || run(node[3], env) ? 1 : 0;
        const a = run(node[2], env), b = run(node[3], env);
        switch (op) {
        case "+": return a + b;
        case "-": return a - b;
        case "*": return a * b;
        case "/": return a / b;
        case "%": return a % b;
        case "^": return Math.pow(a, b);
        case "<": return a < b ? 1 : 0;
        case "<=": return a <= b ? 1 : 0;
        case ">": return a > b ? 1 : 0;
        case ">=": return a >= b ? 1 : 0;
        case "==": return a === b ? 1 : 0;
        default: return a !== b ? 1 : 0;       // !=
        }
    }
    case "call":
        // `fn.apply(null, args)` calls fn with the list `args` as its arguments.
        return FUNCTIONS[node[1]][1].apply(null, node[2].map(a => run(a, env)));
    default:                                    // cond
        return run(node[1], env) ? run(node[2], env) : run(node[3], env);
    }
}

// Evaluates a parsed expression. `env` is { resolve(name), units }.
// Returns { ok, value, error }.
function evaluate(ast, env) {
    try {
        const v = run(ast, env || {});
        if (typeof v !== "number" || !isFinite(v))
            return { ok: false, value: NaN, error: isNaN(v) ? "Not a number" : "Not a finite number" };
        return { ok: true, value: v, error: "" };
    } catch (e) {
        if (e && e.expr)
            return { ok: false, value: NaN, error: e.message };
        throw e;
    }
}

// What a number field does with typed text. On top of parse + evaluate:
//   "1,5"            a lone decimal comma is accepted
//   "+=10" "*=2"     applies to options.current
// options: { resolve, units, current }. Returns { ok, value, error }.
function compute(text, options) {
    const opts = options || {};
    let t = String(text).trim();
    if (t === "")
        return { ok: false, value: NaN, error: "Enter a number" };
    // A regular expression test: optional sign, digits, one comma, digits.
    if (/^[-+]?\d+,\d+$/.test(t))
        t = t.replace(",", ".");
    let relative = "";
    // "+=10": `exec` matches the operator and the rest, as m[1] and m[2].
    const m = /^([-+*\/])=(.*)$/.exec(t);
    if (m) {
        relative = m[1];
        t = m[2];
    }
    const parsed = parse(t);
    if (!parsed.ok)
        return { ok: false, value: NaN, error: parsed.error };
    const result = evaluate(parsed.ast, opts);
    if (!result.ok || relative === "")
        return result;
    const cur = Number(opts.current);
    if (!isFinite(cur))
        return { ok: false, value: NaN, error: "There is no single value to change" };
    const v = relative === "+" ? cur + result.value : relative === "-" ? cur - result.value
            : relative === "*" ? cur * result.value : cur / result.value;
    return isFinite(v) ? { ok: true, value: v, error: "" }
                       : { ok: false, value: NaN, error: "Not a finite number" };
}

// "1, 2, 3" or "1 2 3" as [1, 2, 3]; null unless the text is a list of two
// or more plain numbers (no arithmetic inside a list).
function list(text) {
    const t = String(text).trim();
    if (!/[\s,;]/.test(t))
        return null;
    // Split on commas or semicolons (with any spaces around them), or on spaces.
    const parts = t.split(/\s*[,;]\s*|\s+/).filter(p => p !== "");
    if (parts.length < 2 || (parts.length === 2 && /^[-+]?\d+,\d+$/.test(t)))
        return null;                            // "1,5" is one number with a decimal comma
    const out = [];
    for (const p of parts) {
        if (!/^[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?$/.test(p))
            return null;
        out.push(parseFloat(p));
    }
    return out;
}
