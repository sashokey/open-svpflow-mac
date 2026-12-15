import Foundation
import OpenSVPflowCore

extension SettingDescriptor {
    func options(in document: JSONValue) -> [SettingOption] {
        guard path == "interpolation.mv_radius", document["legacy"] == nil else { return options }
        return options.filter { $0.value != .string("legacy") }
    }

    func accepts(_ value: JSONValue, in document: JSONValue) -> Bool {
        guard supported else { return false }
        switch kind {
        case "choice":
            return options(in: document).contains { $0.value == value }
        case "integer", "number":
            guard let number = value.decimal else { return false }
            return SettingNumberFormat(self).accepts(number)
        default:
            return true
        }
    }
}

extension JSONValue {
    var decimal: Decimal? {
        guard number?.isFinite == true else { return nil }
        return Decimal(string: text)
    }
}

struct SettingNumberFormat: ParseableFormatStyle, ParseStrategy {
    let minimum: Decimal?
    let maximum: Decimal?
    let step: Decimal?
    private let integer: Bool
    private var style = Decimal.FormatStyle.number

    init(_ field: SettingDescriptor) {
        minimum = field.minimum.map { Decimal($0) }
        maximum = field.maximum.map { Decimal($0) }
        step = field.step.map { Decimal($0) }
        integer = field.kind == "integer"
    }

    func locale(_ locale: Locale) -> Self {
        var result = self
        result.style = style.locale(locale)
        return result
    }

    var parseStrategy: Self { self }

    func format(_ value: Decimal) -> String { style.format(value) }

    func parse(_ value: String) throws -> Decimal {
        let number = try Decimal(value, format: style, lenient: false)
        guard accepts(number) else { throw CocoaError(.formatting) }
        return number
    }

    func alignedStep(from current: Decimal, to proposed: Decimal) -> Decimal {
        guard let minimum, let step, step > 0 else { return proposed }
        let position = NSDecimalNumber(decimal: (proposed - minimum) / step)
        let rounding = NSDecimalNumberHandler(
            roundingMode: proposed > current ? .down : .up, scale: 0,
            raiseOnExactness: false, raiseOnOverflow: false, raiseOnUnderflow: false, raiseOnDivideByZero: false
        )
        let index = position.rounding(accordingToBehavior: rounding).decimalValue
        return minimum + index * step
    }

    func accepts(_ number: Decimal) -> Bool {
        guard number.isFinite else { return false }
        if let minimum, number < minimum { return false }
        if let maximum, number > maximum { return false }
        if integer, !isWhole(number) { return false }
        guard let step else { return true }
        return step > 0 && isWhole((number - (minimum ?? 0)) / step)
    }

    private func isWhole(_ number: Decimal) -> Bool {
        number == Decimal(NSDecimalNumber(decimal: number).int64Value)
    }
}
