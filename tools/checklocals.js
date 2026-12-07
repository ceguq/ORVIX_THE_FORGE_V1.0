// Cek sintaks + jumlah local AKTIF untuk file HASIL BUILD.
//
// Pakai: node tools/checklocals.js [path.lua]
// Default: the_forge_v1.lua di root proyek.
//
// Exit code: 0 = OK, 1 = sintaks gagal, 2 = local melebihi batas.
//
// Menghitung LOCAL AKTIF (peak register), bukan jumlah deklarasi:
//   Menggabung modul jadi satu file TIDAK menurunkan local aktif, karena
//   hasil build tetap satu chunk. Yang menurunkan hanya do..end. Kalau
//   sebuah modul menambah local di luar do..end, batas 200 bisa terlampaui
//   walau "LOCALS OK" tetap tercetak oleh pengecek yang cuma load().
//
// Aturan Lua/Luau yang dipakai:
//   * Local hidup sampai akhir blok tempat ia dideklarasikan.
//   * Blok bersarang (do/if/while/for/repeat) menambah register SELAMA blok
//     itu berjalan; setelah selesai register dilepas.
//   * FunctionBody punya register sendiri, tidak menambah beban chunk.

const fs = require("fs");
const path = require("path");

const HARNESS = process.env.LUAU_HARNESS ||
  "C:/Users/ardhi/AppData/Local/Temp/kilo/luau-parse";
const luau = require(path.join(HARNESS, "node_modules", "luau-parser"));

const LIMIT = 200;

const file = process.argv[2] || path.resolve(__dirname, "..", "the_forge_v1.lua");
let src;
try {
  src = fs.readFileSync(file, "utf8");
} catch (e) {
  console.log("GAGAL BACA: " + e.message);
  process.exit(1);
}

// Buang BOM: file ber-BOM gagal parse padahal isinya benar.
if (src.charCodeAt(0) === 0xFEFF) src = src.slice(1);

let ast;
try {
  ast = luau.parse(src);
} catch (e) {
  console.log("SYNTAX ERROR: " + (e.message || String(e)));
  if (e.loc || e.line) console.log(JSON.stringify(e.loc || e.line));
  process.exit(1);
}

// Hitung peak register di satu blok, mulai dari `base` register terpakai.
// Mengembalikan peak absolut.
function peakOfBlock(blockNode, base) {
  let active = base;
  let peak = base;

  for (const st of (blockNode && blockNode.statements) || []) {
    if (!st || typeof st !== "object") continue;

    switch (st.type) {
      case "LocalStatement": {
        active += (st.names || []).length;
        if (active > peak) peak = active;
        break;
      }
      case "LocalFunctionStatement": {
        // `local function f()` juga menempati SATU register di chunk.
        //
        // Tanpa cabang ini, file berisi 88 `local function` dihitung
        // sebagai 0 dan pengecek selalu melaporkan angka jauh di bawah
        // kenyataan (pernah melaporkan 114 padahal peak 192).
        active += 1;
        if (active > peak) peak = active;
        break;
      }
      case "DoStatement": {
        const p = peakOfBlock(st.body, active);
        if (p > peak) peak = p;
        break;
      }
      case "IfStatement": {
        for (const clause of st.clauses || []) {
          if (clause.body) {
            const p = peakOfBlock(clause.body, active);
            if (p > peak) peak = p;
          }
        }
        break;
      }
      case "WhileStatement":
      case "RepeatStatement": {
        const p = peakOfBlock(st.body, active);
        if (p > peak) peak = p;
        break;
      }
      case "NumericForStatement":
      case "GenericForStatement": {
        // Variabel loop sendiri menempati register di dalam blok.
        const extra = (st.variables || st.names || []).length || 1;
        const p = peakOfBlock(st.body, active + extra);
        if (p > peak) peak = p;
        break;
      }
      default:
        break;
    }
  }
  return peak;
}

const peak = peakOfBlock(ast && ast.body, 0);

if (peak > LIMIT) {
  console.log(`LOCALS LEWAT BATAS: ${peak} local aktif (batas ${LIMIT})`);
  process.exit(2);
}

console.log(`LOCALS OK (${peak} local aktif, batas ${LIMIT})`);
process.exit(0);
