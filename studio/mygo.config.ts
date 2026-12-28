import { defineConfig } from "mygo-cli";

export default defineConfig({
  name: "SettingsUI Studio",
  slug: "settingsui-studio",
  identifier: "com.settingsui.studio",
  version: "1.0.0",

  devUrl: "http://localhost:5173",
  devCommand: "bun run dev:web",
  buildCommand: "bun run build:web",
  frontendDist: "dist",
  bindings: "src/mygo.ts",
  out: "build",

  fileAssociations: [
    {
      ext: ["json"],
      name: "SettingsUI Blueprint",
      mimeType: "application/json",
    },
  ],
});
