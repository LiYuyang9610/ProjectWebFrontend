import ElementaryUI

@View
struct AppFooter {
    var body: some View {
        footer(.class("border-t border-zinc-200 dark:border-white/10")) {
            div(.class("mx-auto flex max-w-6xl flex-col gap-2 px-4 py-8 text-sm text-zinc-500 sm:flex-row sm:items-center sm:justify-between sm:px-6 dark:text-zinc-500")) {
                p { "Built with Swift · ElementaryUI · WebAssembly · Tailwind CSS" }
                p {
                    "Radio data by "
                    a(.href("https://www.radio-browser.info/"), .target(.blank), .class("font-medium text-zinc-700 hover:text-brand-600 dark:text-zinc-300 dark:hover:text-brand-300")) { "radio-browser.info" }
                }
            }
        }
    }
}
