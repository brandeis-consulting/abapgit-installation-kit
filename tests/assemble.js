// Test copy of the report: the shipped source plus the tests with table doubles (see README.md).
// node tests/assemble.js <target file>
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
let src = fs.readFileSync(path.join(root, 'src/zaik_install_and_repair.prog.abap'), 'utf8').replace(/\r/g, '');
const from = src.indexOf('CLASS lcl_kit DEFINITION FINAL.');
const to = src.indexOf('\nENDCLASS.', from);
let def = src.slice(from, to);
// the only change to the shipped code: the tests may call private methods
if (def.split('\n  PRIVATE SECTION.').length !== 2) throw new Error('PRIVATE SECTION of LCL_KIT not found once');
def = def.replace('\n  PRIVATE SECTION.', '\n  " tests: private methods are public in this copy');
src = src.slice(0, from) + def + src.slice(to);
const files = fs.readdirSync(__dirname).filter(f => f.endsWith('.abap')).sort();
// the tests change data only through the test environment, never with a writing SQL statement of their own
const writing = /^\s*(DELETE\s+FROM|UPDATE\s+[\w\/(~]+.*\bSET\b|INSERT\s+(INTO\s+)?[\w\/(~)]+\s+(FROM|VALUES)|MODIFY\s+(?!TABLE\b)[\w\/(~)]+\s+FROM|TRUNCATE|EXEC\s+SQL)|\bCL_SQL_|\bADBC/i;
for (const f of files) fs.readFileSync(path.join(__dirname, f), 'utf8').split('\n').forEach((l, i) => {
  if (!/^\s*["*]/.test(l) && writing.test(l)) throw new Error(f + ':' + (i + 1) + ' writes with SQL of its own: ' + l.trim());
});
// every table the kit writes to has to be in the list ONLY_DOUBLES checks
const base = fs.readFileSync(path.join(__dirname, 'zaik_01_base.abap'), 'utf8');
const guarded = base.slice(base.indexOf('METHOD only_doubles.'), base.indexOf('ENDMETHOD.', base.indexOf('METHOD only_doubles.')));
for (const m of src.matchAll(/^\s*(?:DELETE FROM|UPDATE|INSERT INTO)\s+([a-z_0-9\/]+)\s+(?:WHERE|SET|VALUES)/gim))
  if (!guarded.includes("'" + m[1].toUpperCase() + "'")) throw new Error('the kit writes to ' + m[1] + ', which ONLY_DOUBLES does not check');
for (const f of files) src += '\n' + fs.readFileSync(path.join(__dirname, f), 'utf8').replace(/\r/g, '');
src.split('\n').forEach((l, i) => { if (l.length > 255) throw new Error('line ' + (i + 1) + ' is longer than 255 characters'); });
fs.writeFileSync(process.argv[2], src);
console.log(files.length + ' test file(s), ' + src.split('\n').length + ' lines');
