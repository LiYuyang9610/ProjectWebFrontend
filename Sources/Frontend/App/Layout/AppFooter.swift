import ElementaryUI

@View
struct AppFooter {
    var body: some View {
        footer(.class("border-t border-slate-200 bg-white")) {
            div(.class("mx-auto max-w-6xl px-4 py-6 text-sm text-slate-500 sm:px-6")) {
                p { "Built with Swift · ElementaryUI · WebAssembly · Tailwind CSS" }
            }
        }
    }
}
