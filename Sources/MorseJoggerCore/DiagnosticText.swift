//------------------------------------------------------------------------------
//This Source Code Form is subject to the terms of the Mozilla Public
//License, v. 2.0. If a copy of the MPL was not distributed with this
//file, You can obtain one at http://mozilla.org/MPL/2.0/.
//------------------------------------------------------------------------------
/// Stable diagnostic strings shared by producers and legacy log readers.
/// Keep these values unchanged for existing serialized logs.
public enum DiagnosticText {
    public static let rst = "RST"
    public static let serial = "Serial"
    /// Older logs name a wrong serial "Exchange"; it still reads as NR.
    public static let exchange = "Exchange"
    public static let number = "Number"
    public static let zone = "Zone"
    public static let society = "Society"
    public static let state = "State"
    public static let power = "Power"
    public static let name = "Name"
    public static let fdClass = "Class"
    public static let section = "Section"
    public static let location = "Location"
    public static let precedence = "Precedence"
    public static let check = "Check"
    public static let call = "Call"
    public static let callNotePrefix = "CALL —"

    /// MRCE's short error code for a field (`Log.CheckErr`'s `ErrorStrs`,
    /// set in `TQso.CheckExch1` and `CheckExch2`). Anything else, such as a
    /// wrong number of fields, is EXCH.
    public static func code(for error:String) -> String {
        switch error {
        case rst: "RST"
        case serial, exchange, number: "NR"
        case zone: "ZN"
        case society: "SOC"
        case state: "ST"
        case power: "PWR"
        case name: "NAME"
        case fdClass: "CL"
        case section: "SEC"
        case location: "QTH"
        case precedence: "PREC"
        case check: "CHK"
        default: "EXCH"
        }
    }
}
