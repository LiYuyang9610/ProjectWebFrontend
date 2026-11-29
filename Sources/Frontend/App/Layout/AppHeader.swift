import ElementaryUI

/// Top bar: site name + module tabs.
@View
struct AppHeader {
    var router: Router

    var body: some View {
        header(.class("sticky top-0 z-30 border-b border-slate-200 bg-white/90 backdrop-blur")) {
            div(.class("mx-auto max-w-6xl px-4 sm:px-6")) {
                div(.class("flex h-14 items-center gap-3")) {
                    span(.class("flex size-8 items-center justify-center rounded-lg bg-gradient-to-br from-indigo-500 to-violet-500 text-sm font-bold text-white")) { "P" }
                    span(.class("text-base font-semibold text-slate-900")) { "ProjectWeb" }
                }
                nav(.class("-mb-px flex gap-1 overflow-x-auto")) {
                    for module in FeatureModule.all {
                        ModuleTab(module: module, isActive: module.route == router.current)
                    }
                }
            }
        }
    }
}

@View
struct ModuleTab {
    var module: FeatureModule
    var isActive: Bool

    var body: some View {
        if let route = module.route {
            if isActive {
                a(.href(route.hash), .class("flex shrink-0 items-center gap-2 border-b-2 border-indigo-600 px-4 py-3 text-sm font-semibold text-indigo-600")) {
                    span { module.icon }
                    span { module.title }
                }
            } else {
                a(.href(route.hash), .class("flex shrink-0 items-center gap-2 border-b-2 border-transparent px-4 py-3 text-sm font-medium text-slate-500 hover:border-slate-300 hover:text-slate-700")) {
                    span { module.icon }
                    span { module.title }
                }
            }
        } else {
            span(.class("flex shrink-0 cursor-not-allowed items-center gap-2 border-b-2 border-transparent px-4 py-3 text-sm font-medium text-slate-300"), .title("Coming soon")) {
                span { module.icon }
                span { module.title }
                span(.class("rounded-full bg-slate-100 px-1.5 py-0.5 text-[10px] text-slate-400")) { "Soon" }
            }
        }
    }
}
