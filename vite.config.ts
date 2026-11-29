import { defineConfig } from "vite";
import tailwindcss from "@tailwindcss/vite";
import swiftWasm from "@elementary-swift/vite-plugin-swift-wasm";

export default defineConfig({
  plugins: [
    tailwindcss(),
    swiftWasm({ useEmbeddedSDK: true })
  ],
});