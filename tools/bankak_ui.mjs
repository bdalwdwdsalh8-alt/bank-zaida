// Wires the new Bankak-style screens into the home grid and bumps the build number.
import fs from "node:fs";

const log = [];
function must(file, from, to) {
  const src = fs.readFileSync(file, "utf8");
  if (src.includes(to)) {
    log.push(file + " :: already applied (" + to.slice(0, 32) + ")");
    return;
  }
  if (!src.includes(from)) throw new Error("anchor missing in " + file + ": " + from.slice(0, 60));
  fs.writeFileSync(file, src.replace(from, to));
  log.push(file + " :: " + from.slice(0, 40));
}

const HOME = "lib/screens/home.dart";
must(HOME, "import 'features.dart';", "import 'bankak.dart';\nimport 'features.dart';");
must(HOME, "_open(const BillsScreen())", "_open(const ZaidaBillsScreen())");
must(HOME, "_open(const AccountDetailsScreen())", "_open(const ZaidaAccountDetailsScreen())");

must("pubspec.yaml", "version: 1.0.1+2", "version: 1.0.2+3");

console.log("bankak wiring:");
for (const l of log) console.log("  " + l);
