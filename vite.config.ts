import { defineConfig } from "vite";
import tailwindcss from "@tailwindcss/vite";
import swiftWasm from "@elementary-swift/vite-plugin-swift-wasm";

export default defineConfig({
  plugins: [
    tailwindcss(),
    // Use the full (non-Embedded) Swift wasm SDK: Foundation / Codable / full Swift concurrency
    swiftWasm({ useEmbeddedSDK: false })
  ],
});
