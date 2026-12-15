import Domain
import SwiftUI

/// Raíz de cada ventana: aplica el tema elegido a todo lo que contiene (spec 011, RF-14 a RF-20).
///
/// `.preferredColorScheme` en la raíz fija el estilo de la ventana entera: pantallas, hojas,
/// alertas, menús, teclado y los controladores de UIKit que se presentan desde ella. La app deja
/// así de seguir el modo del dispositivo (RF-16).
public struct AppThemeRoot<Content: View>: View {
    @State private var viewModel: AppThemeViewModel
    /// Lo pide la pantalla visible: el editor de una nota con color.
    @State private var statusBarColorScheme: ColorScheme?
    private let content: Content

    /// - Parameters:
    ///   - initialTheme: tema resuelto al arrancar, para que la primera pantalla ya lo tenga (RF-24).
    ///   - observeThemeMode: cambios del tema elegido en "Ajustes".
    public init(
        initialTheme: ThemeMode,
        observeThemeMode: ObserveThemeModeUseCase,
        @ViewBuilder content: () -> Content
    ) {
        _viewModel = State(
            initialValue: AppThemeViewModel(initialTheme: initialTheme, observeThemeMode: observeThemeMode))
        self.content = content()
    }

    public var body: some View {
        content
            .onPreferenceChange(StatusBarColorSchemeKey.self) { statusBarColorScheme = $0 }
            .toolbarColorScheme(statusBarColorScheme, for: .statusBar)
            .preferredColorScheme(viewModel.theme.colorScheme)
            .task { await viewModel.observe() }
    }
}
