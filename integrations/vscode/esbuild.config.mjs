import esbuild from "esbuild";

const production = process.argv[2] === "production";

const context = await esbuild.context({
  entryPoints: ["src/extension.ts"],
  bundle: true,
  // VS Code provides `vscode` at run time; everything else is bundled.
  external: ["vscode"],
  format: "cjs",
  platform: "node",
  target: "node18",
  outfile: "dist/extension.js",
  sourcemap: production ? false : "inline",
  minify: production,
  logLevel: "info",
});

if (production) {
  await context.rebuild();
  await context.dispose();
} else {
  await context.watch();
}
