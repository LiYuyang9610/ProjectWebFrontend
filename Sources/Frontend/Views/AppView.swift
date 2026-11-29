import ElementaryUI

@View
struct AppView: View {
    @State var count = 0

    var body: some View {
        div {
            h1 { "ProjectWeb Portal" }
            p { "counting: \(count)" }
            button { "+1" }
                .onClick { count += 1 }
            div(.class("min-h-screen bg-slate-950 text-slate-100 flex flex-col items-center justify-center p-6")) {
                a(.href("/hello/database"), .class("px-4 py-2 rounded-lg bg-blue-600 hover:bg-blue-500 transition")) {
                    "test database connection"
                }
            }
        }
    }
}