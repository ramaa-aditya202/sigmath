/**
 * Pure safe recursive-descent math expression parser & evaluator (NO eval/Function).
 * Supports +, -, *, /, ^, implicit multiplication (2x, 3(x+1)), constants (pi, e),
 * and sin, cos, tan, sqrt, abs, ln, log, exp, floor, ceil.
 */
(function (global) {
  const FUNCTIONS = {
    sin: Math.sin,
    cos: Math.cos,
    tan: Math.tan,
    sqrt: Math.sqrt,
    abs: Math.abs,
    ln: Math.log,
    log: Math.log10 || ((v) => Math.log(v) / Math.LN10),
    exp: Math.exp,
    floor: Math.floor,
    ceil: Math.ceil,
  };

  const CONSTANTS = {
    pi: Math.PI,
    e: Math.E,
  };

  function tokenize(expr) {
    const tokens = [];
    const s = String(expr || '').trim();
    let i = 0;

    while (i < s.length) {
      const ch = s[i];
      if (/\s/.test(ch)) {
        i++;
        continue;
      }
      if (/[0-9.]/.test(ch)) {
        let num = '';
        while (i < s.length && /[0-9.]/.test(s[i])) {
          num += s[i++];
        }
        const parsed = parseFloat(num);
        if (!Number.isNaN(parsed)) {
          tokens.push({ type: 'num', value: parsed });
        }
        continue;
      }
      if (/[a-zA-Z]/.test(ch)) {
        let id = '';
        while (i < s.length && /[a-zA-Z0-9_]/.test(s[i])) {
          id += s[i++];
        }
        tokens.push({ type: 'id', value: id.toLowerCase() });
        continue;
      }
      if ('+-*/^()'.includes(ch)) {
        tokens.push({ type: 'op', value: ch });
        i++;
        continue;
      }
      i++;
    }

    // Insert implicit multiplication tokens (e.g. 2x -> 2 * x, 2(x+1) -> 2 * (x+1))
    const expanded = [];
    for (let k = 0; k < tokens.length; k++) {
      const curr = tokens[k];
      expanded.push(curr);
      if (k + 1 >= tokens.length) continue;
      const next = tokens[k + 1];

      const currIsVal =
        curr.type === 'num' ||
        (curr.type === 'id' && !FUNCTIONS[curr.value]) ||
        (curr.type === 'op' && curr.value === ')');
      const nextStartsVal =
        next.type === 'num' ||
        next.type === 'id' ||
        (next.type === 'op' && next.value === '(');

      if (currIsVal && nextStartsVal) {
        expanded.push({ type: 'op', value: '*' });
      }
    }
    return expanded;
  }

  function compile(expr) {
    const tokens = tokenize(expr);

    return function evaluate(xVal) {
      let pos = 0;

      function peek() {
        return tokens[pos] || null;
      }
      function consume() {
        return tokens[pos++];
      }

      function parseExpression() {
        let left = parseTerm();
        while (peek() && peek().type === 'op' && (peek().value === '+' || peek().value === '-')) {
          const op = consume().value;
          const right = parseTerm();
          left = op === '+' ? left + right : left - right;
        }
        return left;
      }

      function parseTerm() {
        let left = parsePower();
        while (peek() && peek().type === 'op' && (peek().value === '*' || peek().value === '/')) {
          const op = consume().value;
          const right = parsePower();
          left = op === '*' ? left * right : right === 0 ? NaN : left / right;
        }
        return left;
      }

      function parsePower() {
        const base = parseUnary();
        if (peek() && peek().type === 'op' && peek().value === '^') {
          consume();
          const exp = parsePower();
          return Math.pow(base, exp);
        }
        return base;
      }

      function parseUnary() {
        if (peek() && peek().type === 'op' && peek().value === '-') {
          consume();
          return -parseUnary();
        }
        if (peek() && peek().type === 'op' && peek().value === '+') {
          consume();
          return parseUnary();
        }
        return parsePrimary();
      }

      function parsePrimary() {
        const tok = peek();
        if (!tok) return NaN;

        if (tok.type === 'num') {
          consume();
          return tok.value;
        }

        if (tok.type === 'id') {
          consume();
          if (FUNCTIONS[tok.value]) {
            if (peek() && peek().type === 'op' && peek().value === '(') {
              consume();
              const arg = parseExpression();
              if (peek() && peek().type === 'op' && peek().value === ')') {
                consume();
              }
              return FUNCTIONS[tok.value](arg);
            }
            return FUNCTIONS[tok.value](parseUnary());
          }
          if (tok.value === 'x') return xVal;
          if (Object.prototype.hasOwnProperty.call(CONSTANTS, tok.value)) {
            return CONSTANTS[tok.value];
          }
          return NaN;
        }

        if (tok.type === 'op' && tok.value === '(') {
          consume();
          const val = parseExpression();
          if (peek() && peek().type === 'op' && peek().value === ')') {
            consume();
          }
          return val;
        }

        consume();
        return NaN;
      }

      return parseExpression();
    };
  }

  global.SigmathExpr = { compile: compile };
})(window);
