import fs from 'fs';

const md = fs.readFileSync('public/DOKU.md', 'utf8');
const htmlBody = md
  .split('\n')
  .map((line) => {
    if (line.startsWith('# ')) return `<h1>${line.slice(2)}</h1>`;
    if (line.startsWith('## ')) return `<h2>${line.slice(3)}</h2>`;
    if (line.startsWith('* ')) return `<li>${line.slice(2)}</li>`;
    return line ? `<p>${line}</p>` : '';
  })
  .join('\n')
  .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
  .replace(/\*(.+?)\*/g, '<em>$1</em>');

const page = `<!DOCTYPE html>
<html lang="de">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>GlobeLight – Dokumentation</title>
  <style>
    body { background: #0b0f17; color: #e6edf7; font-family: system-ui, sans-serif; line-height: 1.6; max-width: 780px; margin: 0 auto; padding: 24px 18px; }
    a.back { display: inline-block; background: #1c2638; color: #9ecbff; text-decoration: none; padding: 8px 14px; border-radius: 8px; border: 1px solid rgba(255,255,255,0.15); margin-bottom: 18px; }
    h1 { color: #ffd60a; border-bottom: 1px solid rgba(255,255,255,0.15); padding-bottom: 8px; }
    h2 { color: #9ecbff; margin-top: 1.6em; }
    li { margin-bottom: 8px; }
  </style>
</head>
<body>
  <a class="back" href="./">🌍 Zurück zur 3D-Globus-App</a>
  ${htmlBody}
</body>
</html>`;

fs.writeFileSync('dist/doku.html', page);
fs.copyFileSync('public/DOKU.md', 'dist/DOKU.md');
console.log('dist/doku.html erfolgreich aus public/DOKU.md erzeugt.');
fs.writeFileSync('dist/.nojekyll', '');
