import Domain
import SwiftUI
import Testing
import UIKit

@testable import Presentation

/// Cómo se dibuja el contenido con tareas en el `UITextView` del editor (spec 007, RF-22,
/// RF-29 a RF-31, RF-35; plan D-8, D-9).
@MainActor
struct FormattedTextAttributesTests {
    private let palette = FormattedTextAttributes.Palette(text: .black, secondary: .gray, accent: .blue)

    /// "Leche" (completada, "Le" en negrita) · "Pan" (pendiente, tachado por el usuario) · "Fin" (texto).
    private let content = NoteContent.lines(
        (.styled(("Le", .bold), ("che", [])), .done),
        (.styled(("Pan", .strikethrough)), .pending),
        ("Fin", .text)
    )

    private func attributes(at offset: Int) -> [NSAttributedString.Key: Any] {
        FormattedTextAttributes.attributedString(for: content, palette: palette).attributes(
            at: offset, effectiveRange: nil)
    }

    private func isBold(_ attributes: [NSAttributedString.Key: Any]) -> Bool {
        (attributes[.font] as? UIFont)?.fontDescriptor.symbolicTraits.contains(.traitBold) == true
    }

    private func isStruckThrough(_ attributes: [NSAttributedString.Key: Any]) -> Bool {
        (attributes[.strikethroughStyle] as? Int ?? 0) != 0
    }

    private func paragraph(_ attributes: [NSAttributedString.Key: Any]) throws -> NSParagraphStyle {
        try #require(attributes[.paragraphStyle] as? NSParagraphStyle)
    }

    @Test("given content with tasks when building the attributed string then its string is the content plain text")
    func stringEqualsPlainText() {
        let attributed = FormattedTextAttributes.attributedString(for: content, palette: palette)

        #expect(attributed.string == content.text.plainText)
    }

    @Test(
        "given a completed task when building the attributed string then all of it is struck through with the secondary color (RF-29, RF-30)"
    )
    func completedTaskStruckThroughAndSecondary() {
        for offset in 0..<5 {
            let attributes = attributes(at: offset)
            #expect(isStruckThrough(attributes))
            #expect(attributes[.foregroundColor] as? UIColor == palette.secondary)
        }
    }

    @Test("given a completed task with bold when building the attributed string then the bold is kept (RF-31, RF-35)")
    func completedTaskKeepsBold() {
        #expect(isBold(attributes(at: 0)))
        #expect(isBold(attributes(at: 2)) == false)
    }

    @Test(
        "given a pending task struck through by the user when building the attributed string then it keeps its strikethrough and the text color (RF-31)"
    )
    func pendingTaskKeepsStoredStrikethrough() {
        let attributes = attributes(at: 6)

        #expect(isStruckThrough(attributes))
        #expect(attributes[.foregroundColor] as? UIColor == palette.text)
    }

    @Test(
        "given a text line after tasks when building the attributed string then it has no strikethrough, the text color and no indent"
    )
    func textLineWithoutIndent() throws {
        let attributes = attributes(at: 10)

        #expect(isStruckThrough(attributes) == false)
        #expect(attributes[.foregroundColor] as? UIColor == palette.text)
        let paragraph = try paragraph(attributes)
        #expect(paragraph.firstLineHeadIndent == 0)
        #expect(paragraph.headIndent == 0)
        #expect(paragraph.paragraphSpacingBefore == 0)
    }

    @Test(
        "given task lines when building the attributed string then they and their newline are indented for the checkbox (RF-22, D-8)",
        arguments: [0, 5, 6, 9])
    func taskLinesIndented(offset: Int) throws {
        let paragraph = try paragraph(attributes(at: offset))

        #expect(paragraph.firstLineHeadIndent == FormattedTextAttributes.taskIndent)
        #expect(paragraph.headIndent == FormattedTextAttributes.taskIndent)
    }

    @Test(
        "given a task line when building the attributed string then its row reaches the task row pitch (Figma 4:1656)")
    func taskRowPitch() throws {
        let paragraph = try paragraph(attributes(at: 6))
        let lineHeight = FormattedTextAttributes.baseFont.lineHeight

        #expect(paragraph.paragraphSpacingBefore == max(0, FormattedTextAttributes.taskRowPitch - lineHeight))
        #expect(FormattedTextAttributes.taskRowPitch == 36)
    }

    @Test("given an empty content when building the attributed string then it is empty")
    func emptyContent() {
        let attributed = FormattedTextAttributes.attributedString(for: NoteContent(blocks: []), palette: palette)

        #expect(attributed.length == 0)
    }
}

/// Contraste de las casillas sobre el fondo del editor (plan 007, Riesgos; WCAG 1.4.11: 3:1).
@MainActor
struct TaskCheckboxContrastTests {
    private static let minimumRatio = 3.0

    /// Combinaciones que hoy no llegan a 3:1 (medido el 2026-12-04). Pendiente de decidir con el
    /// usuario si se cambian los colores (plan 007, Riesgos): no se cambian sin consultarlo.
    /// - Borde pendiente (`Palette.textSecondary`): rosa 2,76:1 y lavanda 2,95:1, en claro y oscuro.
    /// - Relleno completada sin color en claro (`Palette.accent`, aguamarina, sobre el fondo): 1,40:1.
    private static let knownLowBorders: Set<NoteColor> = [.pink, .lavender]

    private func expectContrast(
        _ ratio: Double, isKnownIssue: Bool, _ label: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard isKnownIssue else {
            #expect(ratio >= Self.minimumRatio, "\(label): \(ratio)", sourceLocation: sourceLocation)
            return
        }
        withKnownIssue("Contraste por debajo de 3:1 pendiente de decisión (plan 007, Riesgos)") {
            #expect(ratio >= Self.minimumRatio, "\(label): \(ratio)", sourceLocation: sourceLocation)
        }
    }

    /// Las notas con color se dibujan con el esquema claro aunque el dispositivo esté en oscuro.
    private func resolved(_ color: Color, for note: NoteColor, dark: Bool) -> UIColor {
        let usesLight = NoteEditorColors(for: note).usesLightScheme
        let style: UIUserInterfaceStyle = (dark && !usesLight) ? .dark : .light
        return UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }

    private func components(_ color: UIColor) -> (r: Double, g: Double, b: Double, a: Double) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b), Double(a))
    }

    /// Luminancia relativa WCAG del color, mezclado antes con `background` si es translúcido.
    private func luminance(of color: UIColor, over background: UIColor) -> Double {
        let fg = components(color)
        let bg = components(background)
        func channel(_ f: Double, _ b: Double) -> Double {
            let c = min(max(f * fg.a + b * (1 - fg.a), 0), 1)
            return c <= 0.040_45 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(fg.r, bg.r) + 0.7152 * channel(fg.g, bg.g) + 0.0722 * channel(fg.b, bg.b)
    }

    private func contrast(_ color: UIColor, on background: UIColor) -> Double {
        let l1 = luminance(of: color, over: background)
        let l2 = luminance(of: background, over: .white)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    @Test("given the plain background when resolved in light and dark then they differ (the asset colors are dynamic)")
    func colorsResolvePerMode() {
        #expect(
            resolved(Palette.background, for: .plain, dark: false)
                != resolved(Palette.background, for: .plain, dark: true))
    }

    @Test(
        "given each note color in light and dark when drawing a pending checkbox then its border reaches 3:1 on the editor background",
        arguments: NoteColor.allCases, [false, true])
    func pendingBorderContrast(note: NoteColor, dark: Bool) {
        let background = resolved(NoteEditorColors(for: note).background, for: note, dark: dark)
        let border = resolved(Palette.textSecondary, for: note, dark: dark)

        let ratio = contrast(border, on: background)

        expectContrast(ratio, isKnownIssue: Self.knownLowBorders.contains(note), "\(note) \(dark ? "dark" : "light")")
    }

    @Test(
        "given each note color in light and dark when drawing a completed checkbox then its fill reaches 3:1 on the editor background",
        arguments: NoteColor.allCases, [false, true])
    func completedFillContrast(note: NoteColor, dark: Bool) {
        let colors = NoteEditorColors(for: note)
        let background = resolved(colors.background, for: note, dark: dark)
        let fill = resolved(colors.accent, for: note, dark: dark)

        let ratio = contrast(fill, on: background)

        expectContrast(ratio, isKnownIssue: note == .plain && !dark, "\(note) \(dark ? "dark" : "light")")
    }
}
