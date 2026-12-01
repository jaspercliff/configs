const fs = require("node:fs");

const parserPath = process.argv[2];
if (!parserPath) {
  throw new Error("missing @xml-tools/parser path");
}

const { parse } = require(parserPath);
const input = fs.readFileSync(0, "utf8");
// IntelliJ IDEA 默认 XML 代码样式：4 空格缩进，右边距 120。
const indentUnit = "    ";
const printWidth = 120;
// mapper 根节点的直接子元素之间空一行，避免每个 statement 挤在一起
const topLevelDepth = 0;

function rawNode(node) {
  const location = node.location || node;
  return input.slice(location.startOffset, location.endOffset + 1);
}

function childToken(node, name) {
  return node.children[name]?.[0];
}

function elementName(node) {
  return childToken(node, "Name").image;
}

function attributes(node) {
  return (node.children.attribute || []).map((attribute) => {
    const { Name, EQUALS, STRING } = attribute.children;
    return {
      name: Name[0].image,
      printed: `${Name[0].image}=${STRING[0].image}`,
    };
  });
}

function shouldSplitAttributes(node, depth, inline) {
  const attrs = attributes(node);
  if (attrs.length === 0) {
    return false;
  }

  // IDEA：能放进右边距就保持一行，只有超宽才把每个属性放到续行（缩进 +4）。
  const prefix = inline ? "" : indentUnit.repeat(depth);
  const singleLine = `${prefix}<${elementName(node)}${attrs
    .map(({ printed }) => ` ${printed}`)
    .join("")}${node.children.SLASH_CLOSE ? "/>" : ">"}`;
  return singleLine.length > printWidth;
}

function openTag(node, selfClosing, depth, inline) {
  const name = elementName(node);
  const attrs = attributes(node);
  const prefix = inline ? "" : indentUnit.repeat(depth);
  const close = selfClosing ? "/>" : ">";

  if (!shouldSplitAttributes(node, depth, inline)) {
    return `${prefix}<${name}${attrs.map(({ printed }) => ` ${printed}`).join("")}${close}`;
  }

  const attrIndent = inline ? indentUnit : indentUnit.repeat(depth + 1);
  const lines = [`${prefix}<${name}`];
  for (const { printed } of attrs) {
    lines.push(`${attrIndent}${printed}`);
  }
  lines.push(`${prefix}${selfClosing ? "/>" : ">"}`);
  return lines.join("\n");
}

function closeTag(node, depth, inline) {
  const prefix = inline ? "" : indentUnit.repeat(depth);
  return `${prefix}</${childToken(node, "END_NAME").image}>`;
}

function preservesWhitespace(node) {
  if (elementName(node) === "xsl:text") {
    return true;
  }

  return attributes(node).some(({ name }) => {
    if (name !== "xml:space") {
      return false;
    }

    const attribute = node.children.attribute.find(
      (candidate) => candidate.children.Name[0].image === name
    );
    const value = attribute.children.STRING[0].image.slice(1, -1);
    return value === "preserve";
  });
}

function contentItems(content) {
  const items = [];
  const add = (kind, node, raw, textLike = false) => {
    const location = node.location || node;
    items.push({
      kind,
      node,
      raw,
      textLike,
      start: location.startOffset,
      end: location.endOffset,
    });
  };

  for (const chardata of content.children.chardata || []) {
    const token = chardata.children.TEXT?.[0] || chardata.children.SEA_WS[0];
    const raw = token.image;
    add(/^[ \t\r\n]*$/.test(raw) ? "ws" : "text", token, raw, true);
  }

  for (const reference of content.children.reference || []) {
    add("text", reference, rawNode(reference), true);
  }

  for (const token of content.children.CData || []) {
    add("text", token, token.image, true);
  }

  for (const token of content.children.Comment || []) {
    add("comment", token, token.image);
  }

  for (const token of content.children.PROCESSING_INSTRUCTION || []) {
    add("pi", token, token.image);
  }

  for (const element of content.children.element || []) {
    add("element", element, rawNode(element));
  }

  items.sort((left, right) => left.start - right.start);

  const merged = [];
  for (const item of items) {
    const previous = merged[merged.length - 1];
    if (previous?.textLike && item.textLike && previous.end + 1 === item.start) {
      previous.raw += item.raw;
      previous.end = item.end;
      previous.kind = /^[ \t\r\n]*$/.test(previous.raw) ? "ws" : "text";
    } else {
      merged.push(item);
    }
  }

  return merged;
}

function trimStructuralWhitespace(raw) {
  return raw.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, "");
}

function scanSqlLine(line, state) {
  for (let index = 0; index < line.length; index += 1) {
    const char = line[index];
    const next = line[index + 1];

    if (state.inCData) {
      if (line.startsWith("]]>", index)) {
        state.inCData = false;
        index += 2;
      }
      continue;
    }

    if (state.dollarQuote) {
      if (line.startsWith(state.dollarQuote, index)) {
        index += state.dollarQuote.length - 1;
        state.dollarQuote = null;
      }
      continue;
    }

    if (state.quote) {
      if (char === "\\" && state.quote !== "]") {
        index += 1;
      } else if (char === state.quote) {
        if (next === state.quote) {
          index += 1;
        } else {
          state.quote = null;
        }
      }
      continue;
    }

    if (state.inBlockComment) {
      if (char === "*" && next === "/") {
        state.inBlockComment = false;
        index += 1;
      }
      continue;
    }

    if (line.startsWith("<![CDATA[", index)) {
      state.inCData = true;
      index += 8;
      continue;
    }
    if (char === "-" && next === "-") {
      break;
    }
    if (char === "/" && next === "*") {
      state.inBlockComment = true;
      index += 1;
      continue;
    }
    if (char === "'" || char === '"' || char === "`") {
      state.quote = char;
      continue;
    }
    if (char === "[") {
      state.quote = "]";
      continue;
    }
    if (char === "$") {
      const match = line.slice(index).match(/^\$(?:[A-Za-z_][A-Za-z0-9_]*)?\$/);
      if (match) {
        state.dollarQuote = match[0];
        index += match[0].length - 1;
      }
    }
  }
}

function formatText(raw, depth) {
  const trimmed = trimStructuralWhitespace(raw);
  if (!trimmed) {
    return "";
  }

  const state = {
    quote: null,
    dollarQuote: null,
    inCData: false,
    inBlockComment: false,
  };
  const lines = trimmed.split("\n").map((line) => {
    const protectedLine = state.quote !== null || state.dollarQuote !== null || state.inCData;
    scanSqlLine(line, state);
    return { line, protectedLine };
  });
  const indents = lines
    .slice(1)
    .filter(({ line, protectedLine }) => !protectedLine && /[^ \t\r]/.test(line))
    .map(({ line }) => line.match(/^[ \t]*/)[0].length);
  const commonIndent = indents.length > 0 ? Math.min(...indents) : 0;
  const targetIndent = indentUnit.repeat(depth);

  return lines
    .map(({ line, protectedLine }, index) => {
      if (protectedLine) {
        return line;
      }
      if (!/[^ \t\r]/.test(line)) {
        return "";
      }
      if (index === 0) {
        return `${targetIndent}${line}`;
      }
      const leading = line.match(/^[ \t]*/)[0];
      const extra = " ".repeat(leading.length - commonIndent);
      return `${targetIndent}${extra}${line.slice(leading.length)}`;
    })
    .join("\n");
}

function formatElement(node, depth, inline = false, preserveAncestor = false) {
  const contentNode = node.children.content?.[0];
  const items = contentNode ? contentItems(contentNode) : [];
  const meaningful = items.filter(({ kind }) => kind !== "ws");
  const preserve = preserveAncestor || preservesWhitespace(node);

  if (preserve && contentNode) {
    const startClose = childToken(node, "START_CLOSE");
    const slashOpen = childToken(node, "SLASH_OPEN");
    const raw = input.slice(startClose.endOffset + 1, slashOpen.startOffset);
    return `${openTag(node, false, depth, inline)}${raw}${closeTag(node, depth, true)}`;
  }

  if (meaningful.length === 0) {
    return openTag(node, true, depth, inline);
  }

  if (meaningful.length === 1 && meaningful[0].textLike) {
    const trimmed = trimStructuralWhitespace(meaningful[0].raw);
    const prefix = inline ? "" : indentUnit.repeat(depth);
    const candidate = `${prefix}<${elementName(node)}${attributes(node)
      .map(({ printed }) => ` ${printed}`)
      .join("")}>${trimmed}</${childToken(node, "END_NAME").image}>`;

    if (
      !shouldSplitAttributes(node, depth, inline) &&
      !trimmed.includes("\n") &&
      candidate.length <= printWidth
    ) {
      return candidate;
    }
  }

  const lines = [openTag(node, false, depth, inline)];
  let hasElementChild = false;
  let commentGroupStarted = false;
  for (const item of meaningful) {
    if (item.kind === "element") {
      // 注释是下一个元素的说明，空行放在注释组之前，不让注释和元素分开
      if (depth === topLevelDepth && hasElementChild && !commentGroupStarted) {
        lines.push("");
      }
      lines.push(formatElement(item.node, depth + 1, false, preserve));
      hasElementChild = true;
      commentGroupStarted = false;
    } else if (item.kind === "text") {
      lines.push(formatText(item.raw, depth + 1));
      commentGroupStarted = false;
    } else {
      if (depth === topLevelDepth && hasElementChild && !commentGroupStarted) {
        lines.push("");
      }
      lines.push(`${inline ? "" : indentUnit.repeat(depth + 1)}${item.raw}`);
      commentGroupStarted = true;
    }
  }
  lines.push(closeTag(node, depth, inline));
  return lines.join("\n");
}

function formatDocument(document) {
  const items = [];
  const add = (kind, node) => {
    const location = node.location || node;
    items.push({ kind, node, start: location.startOffset });
  };

  if (document.children.prolog) {
    add("raw", document.children.prolog[0]);
  }
  if (document.children.docTypeDecl) {
    add("raw", document.children.docTypeDecl[0]);
  }
  for (const misc of document.children.misc || []) {
    if (!misc.children.SEA_WS) {
      add("raw", misc);
    }
  }
  if (document.children.element) {
    add("element", document.children.element[0]);
  }

  items.sort((left, right) => left.start - right.start);
  const output = items.map(({ kind, node }) =>
    kind === "element" ? formatElement(node, 0) : rawNode(node)
  );
  return `${output.join("\n")}\n`;
}

function fail(message, line, column) {
  const error = new SyntaxError(`${message} (${line}:${column})`);
  error.loc = { start: { line, column } };
  throw error;
}

try {
  const { cst, lexErrors, parseErrors } = parse(input);
  if (lexErrors.length > 0) {
    const error = lexErrors[0];
    fail(error.message, error.line, error.column);
  }
  if (parseErrors.length > 0) {
    const error = parseErrors[0];
    fail(error.message, error.token.startLine, error.token.startColumn);
  }
  process.stdout.write(formatDocument(cst));
} catch (error) {
  console.error(`xml formatter: ${error.message}`);
  process.exitCode = 1;
}
