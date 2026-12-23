// Fabrique les mutants d'un fichier Lua : une seule petite faute à la fois, à partir de l'arbre luaparse.
// Chaque faute garde les numéros de ligne du fichier.
const luaparse = require("luaparse");

const SWAPS = {
  "<": ["<=", ">="], "<=": ["<", ">"], ">": [">=", "<="], ">=": [">", "<"],
  "==": ["~="], "~=": ["=="], "+": ["-"], "-": ["+"], "*": ["/"], "/": ["*"],
  and: ["or"], or: ["and"],
};
const FAMILY = {
  "<": "limite", "<=": "limite", ">": "limite", ">=": "limite", "==": "égalité", "~=": "égalité",
  "+": "calcul", "-": "calcul", "*": "calcul", "/": "calcul", and: "logique", or: "logique",
};

// L'opérateur entre deux opérandes, en ignorant les commentaires.
function operatorAt(source, from, to, operator) {
  const gap = source.slice(from, to).replace(/--[^\n]*/g, (comment) => " ".repeat(comment.length));
  const at = gap.indexOf(operator);
  return at < 0 ? -1 : from + at;
}

function mutantsOf(source) {
  const tree = luaparse.parse(source, { luaVersion: "5.1", ranges: true, locations: true });
  const found = [];
  const lineAt = (offset) => source.slice(0, offset).split("\n").length;

  function add(kind, from, to, text, statement) {
    found.push({ kind, from, to, text, line: lineAt(from), span: [statement.loc.start.line, statement.loc.end.line] });
  }

  function visit(node, statement) {
    if (!node || typeof node !== "object") return;
    if (Array.isArray(node)) { for (const item of node) visit(item, statement); return; }
    if (!node.type) return;
    if (/Statement$|^FunctionDeclaration$/.test(node.type)) statement = node;
    if (node.type === "BinaryExpression" || node.type === "LogicalExpression") {
      const at = operatorAt(source, node.left.range[1], node.right.range[0], node.operator);
      if (at >= 0) {
        for (const other of SWAPS[node.operator] || []) add(FAMILY[node.operator], at, at + node.operator.length, other, statement);
      }
    } else if (node.type === "UnaryExpression" && (node.operator === "not" || node.operator === "-")) {
      add(node.operator === "not" ? "négation" : "calcul", node.range[0], node.range[0] + node.operator.length, "", statement);
    } else if (node.type === "NumericLiteral") {
      add("constante", node.range[0], node.range[1], String(node.value + 1), statement);
    } else if (node.type === "BooleanLiteral") {
      add("booléen", node.range[0], node.range[1], String(!node.value), statement);
    } else if (/^(If|Elseif|Else)Clause$/.test(node.type)) {
      const last = node.body[node.body.length - 1];
      if (last && /^(Return|Break)Statement$/.test(last.type)) {
        const lines = source.slice(last.range[0], last.range[1]).split("\n").length - 1;
        add(last.type === "ReturnStatement" ? "retour" : "arrêt", last.range[0], last.range[1], "do end" + "\n".repeat(lines), last);
      }
    }
    for (const key of Object.keys(node)) if (key !== "loc" && key !== "range") visit(node[key], statement);
  }
  visit(tree.body, tree.body[0]);

  const rows = source.split("\n");
  return found.sort((a, b) => a.from - b.from || (a.text < b.text ? -1 : 1)).map((mutant) => {
    const changed = source.slice(0, mutant.from) + mutant.text + source.slice(mutant.to);
    return { ...mutant, source: changed, before: rows[mutant.line - 1].trim(), after: changed.split("\n")[mutant.line - 1].trim() };
  });
}

module.exports = { mutantsOf };
