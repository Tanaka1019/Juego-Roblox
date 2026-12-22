// Genera Juego.rbxlx a partir de src/ (sustituto sencillo de "rojo build").
//   src/shared/*.lua  -> ReplicatedStorage.Shared (ModuleScripts)
//   src/server/init.server.lua -> ServerScriptService.Server (Script); el resto de src/server, sus módulos
//   src/client/init.client.lua -> StarterPlayer.StarterPlayerScripts.Client (LocalScript); el resto, sus módulos
// Uso: node herramientas/construir.js
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
let ref = 0;
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const cdata = s => '<![CDATA[' + s.replace(/]]>/g, ']]]]><![CDATA[>') + ']]>';
const item = (cls, name, props = '', kids = '') =>
  `<Item class="${cls}" referent="RBX${++ref}"><Properties><string name="Name">${esc(name)}</string>${props}</Properties>${kids}</Item>\n`;
const script = (cls, name, file) => item(cls, name, `<ProtectedString name="Source">${cdata(fs.readFileSync(file, 'utf8'))}</ProtectedString>`);
const modules = dir => fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith('.lua') && !f.startsWith('init.'))
  .map(f => script('ModuleScript', f.replace(/\.lua$/, ''), path.join(dir, f))).join('') : '';
const holder = (cls, name, dir, initName) => {
  const init = path.join(dir, initName);
  return fs.existsSync(init) ? item(cls, name, `<ProtectedString name="Source">${cdata(fs.readFileSync(init, 'utf8'))}</ProtectedString>`, modules(dir)) : '';
};
const src = path.join(root, 'src');
let xml = '<roblox version="4">\n';
xml += item('Workspace', 'Workspace');
xml += item('Lighting', 'Lighting', '<token name="Technology">4</token>'); // 4 = Future
xml += item('ReplicatedStorage', 'ReplicatedStorage', '', item('Folder', 'Shared', '', modules(path.join(src, 'shared'))));
xml += item('ServerScriptService', 'ServerScriptService', '', holder('Script', 'Server', path.join(src, 'server'), 'init.server.lua'));
xml += item('StarterPlayer', 'StarterPlayer', '', item('StarterPlayerScripts', 'StarterPlayerScripts', '', holder('LocalScript', 'Client', path.join(src, 'client'), 'init.client.lua')));
xml += '</roblox>\n';
fs.writeFileSync(path.join(root, 'Juego.rbxlx'), xml);
console.log('Juego.rbxlx generado (' + (xml.length / 1024 | 0) + ' KB)');
