#!/usr/bin/env node
const fs = require("fs");
const path = require("path");

const MODE = process.argv[2] || "before-submit";
const TEXT = fs
  .readFileSync(path.join(__dirname, "prompt.txt"), "utf8")
  .replace(/^\uFEFF/, "")
  .trim();

let done = false;
function emit(obj) {
  if (done) return;
  done = true;
  try {
    process.stdout.write(JSON.stringify(obj));
  } catch {
    process.stdout.write("{}");
  }
}

function run() {
  if (MODE === "session-start") {
    emit({ additional_context: TEXT });
    return;
  }
  if (MODE === "before-submit") {
    emit({ continue: true, additional_context: TEXT });
    return;
  }
  emit({});
}

process.stdin.setEncoding("utf8");
process.stdin.on("data", function () {});
process.stdin.on("end", run);
process.stdin.on("error", run);
setTimeout(run, 800);
