const fs = require('fs');
const path = require('path');

const BUILD = 'build';
// 允许源文件带 UTF-8 BOM（Windows 编辑器另存后常见）
const readJson = f => JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));
const en = readJson('app.en.json');

function esc(s) {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

function writeResw(file, entries) {
  const lines = [];
  lines.push('<?xml version="1.0" encoding="utf-8"?>');
  lines.push('<root>');
  lines.push('  <resheader name="resmimetype"><value>text/microsoft-resx</value></resheader>');
  lines.push('  <resheader name="version"><value>2.0</value></resheader>');
  for (const e of entries) {
    lines.push('  <data name="' + esc(e.name) + '" xml:space="preserve"><value>' + esc(e.value) + '</value></data>');
  }
  lines.push('</root>');
  fs.mkdirSync(path.dirname(file), { recursive: true });
  // 带 BOM 写入：makepri / 资源编辑器可稳定识别 UTF-8，Windows 查看器也不再乱码
  fs.writeFileSync(file, '\uFEFF' + lines.join('\n'), 'utf8');
}

// zh.named.json: { "<resourceName>": "<chinese>" }
const namedFile = process.argv[2];
let named = {};
if (namedFile) named = readJson(namedFile);

const zh = [];
const known = new Set(en.map(e => e.name));
for (const e of en) {
  const t = named[e.name];
  if (typeof t === 'string' && t.length) zh.push({ name: e.name, value: t });
}
// extra keys not in the original resource set (e.g. x:Uid style names)
for (const k of Object.keys(named)) {
  if (!known.has(k)) zh.push({ name: k, value: named[k] });
}

console.log('zh entries: ' + zh.length + '  (base ' + en.length + ', extra ' + zh.filter(z => !known.has(z.name)).length + ')');

const mode = process.argv[3] || 'lang';
if (mode === 'default') {
  // Chinese in the default (no-qualifier) block: always shown, no language resolution
  const merged = en.map(e => ({ name: e.name, value: (named[e.name] || e.value) }));
  for (const k of Object.keys(named)) if (!known.has(k)) merged.push({ name: k, value: named[k] });
  writeResw(path.join(BUILD, 'Resources.resw'), merged);
  fs.rmSync(path.join(BUILD, 'zh-CN'), { recursive: true, force: true });
  console.log('mode=default: wrote build/Resources.resw with ' + merged.length + ' entries (Chinese inline)');
} else {
  writeResw(path.join(BUILD, 'Resources.resw'), en);
  writeResw(path.join(BUILD, 'zh-CN', 'Resources.resw'), zh);
  console.log('mode=lang: wrote build/Resources.resw and build/zh-CN/Resources.resw');
}

const priconfig = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<resources targetOsVersion="10.0.0" majorVersion="1">
	<index root="\\" startIndexAt="\\">
		<default>
			<qualifier name="Language" value="en-US"/>
			<qualifier name="Contrast" value="standard"/>
			<qualifier name="Scale" value="100"/>
			<qualifier name="HomeRegion" value="001"/>
			<qualifier name="TargetSize" value="256"/>
			<qualifier name="LayoutDirection" value="LTR"/>
			<qualifier name="Theme" value="dark"/>
			<qualifier name="AlternateForm" value=""/>
			<qualifier name="DXFeatureLevel" value="DX9"/>
			<qualifier name="Configuration" value=""/>
			<qualifier name="DeviceFamily" value="Universal"/>
			<qualifier name="Custom" value=""/>
		</default>
		<indexer-config type="folder" foldernameAsQualifier="true" filenameAsQualifier="true" qualifierDelimiter="."/>
		<indexer-config type="resw" convertDotsToSlashes="true" initialPath="tsgui\\"/>
		<indexer-config type="resjson" initialPath=""/>
		<indexer-config type="PRI"/>
	</index>
</resources>
`;
fs.writeFileSync('priconfig2.xml', priconfig, 'utf8');
console.log('wrote priconfig2.xml');
