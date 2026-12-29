import SwiftUI

/// A field of a form, under its small label.
struct FormField<Field: View>: View {
    let label: String
    @ViewBuilder let field: Field

    init(_ label: LocalizedStringResource, @ViewBuilder field: () -> Field) { self.init(String(localized: label), field: field) }
    init(_ label: String, @ViewBuilder field: () -> Field) {
        self.label = label
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(.quiet).accessibilityHidden(true) // the field says it
            field.font(.body.weight(.medium)).frame(minHeight: 24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
