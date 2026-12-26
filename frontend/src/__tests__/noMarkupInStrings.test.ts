/**
 * Regression guard: user-facing copy must never be a string containing HTML
 * markup. React renders such strings as literal text, so a `'Verify Your
 * <span className="…">Email</span>'` reaches the screen as visible tag soup
 * instead of styled text (see VerifyRegistrationOtp). Styling belongs in JSX,
 * not in the string.
 *
 * The scan walks every .ts/.tsx string literal and template literal in src/
 * with the TypeScript compiler. Two strings are deliberately HTML because
 * they are handed to an HTML sink (Leaflet attribution, video srcdoc); they
 * are allow-listed by snippet so a new leak in the same file still fails.
 */
import { describe, expect, it } from 'vitest';
import fs from 'node:fs';
import path from 'node:path';
import ts from 'typescript';

const SRC = path.resolve(__dirname, '..');
const MARKUP = /<\/?(span|strong|b|i|em|br|p|div|a|small|sup|sub)\b[^>]*>/i;

const ALLOWED: { file: string; snippet: string }[] = [
  // Leaflet attribution is injected as HTML by the map library.
  { file: 'components/features/feed/LocationPicker.tsx', snippet: 'openstreetmap.org/copyright' },
  // srcdoc for the live-room iframe.
  { file: 'pages/app/LiveRoom.tsx', snippet: '<video id=' },
];

function sourceFiles(dir: string): string[] {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === '__tests__') return [];
      return sourceFiles(full);
    }
    if (!/\.(ts|tsx)$/.test(entry.name) || entry.name.endsWith('.d.ts')) return [];
    if (/\.(test|spec)\.(ts|tsx)$/.test(entry.name)) return [];
    return [full];
  });
}

describe('no HTML markup inside string literals', () => {
  it('keeps styling in JSX, not in user-facing strings', () => {
    const leaks: string[] = [];
    for (const file of sourceFiles(SRC)) {
      const rel = path.relative(SRC, file).split(path.sep).join('/');
      const source = ts.createSourceFile(
        file,
        fs.readFileSync(file, 'utf8'),
        ts.ScriptTarget.Latest,
        true,
        file.endsWith('.tsx') ? ts.ScriptKind.TSX : ts.ScriptKind.TS,
      );
      const visit = (node: ts.Node) => {
        if (
          ts.isStringLiteral(node) ||
          ts.isNoSubstitutionTemplateLiteral(node) ||
          ts.isTemplateExpression(node)
        ) {
          const text = node.getText(source);
          if (
            MARKUP.test(text) &&
            !ALLOWED.some((a) => a.file === rel && text.includes(a.snippet))
          ) {
            const line = source.getLineAndCharacterOfPosition(node.getStart(source)).line + 1;
            leaks.push(`${rel}:${line} ${text.slice(0, 120)}`);
          }
        }
        ts.forEachChild(node, visit);
      };
      visit(source);
    }
    expect(leaks, leaks.join('\n')).toEqual([]);
  });
});
