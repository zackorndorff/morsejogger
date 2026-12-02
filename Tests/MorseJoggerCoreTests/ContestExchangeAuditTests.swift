//------------------------------------------------------------------------------
//This Source Code Form is subject to the terms of the Mozilla Public
//License, v. 2.0. If a copy of the MPL was not distributed with this
//file, You can obtain one at http://mozilla.org/MPL/2.0/.
//------------------------------------------------------------------------------
import XCTest
@testable import MorseJoggerCore

final class ContestExchangeAuditTests: XCTestCase {
    private func settings(_ contest: ContestID, call: String = "VE3NEA") -> ContestSettings {
        var result = ContestSettings()
        result.contest = contest
        result.myCall = call
        result.mode = .single
        result.seed = 42
        result.effects = .all(false)
        return result
    }

    private func caller(_ contest: ContestID, _ record: HistoryRecord, home: String = "VE3NEA") throws -> (ContestSettings, Station) {
        var s = settings(contest, call: home)
        s.customCalls = [record.call]
        s.customRecords[record.call] = record
        let game = ContestSimulator(settings: s)
        game.start()
        game.tick(6.0 * 512.0 / 11025.0)
        let station = try XCTUnwrap(game.pileup.first)
        XCTAssertEqual(station.call, record.call)
        XCTAssertTrue(ContestRules.isExchangeStructurallyValid(s, received: station.exchange, expected: station.exchange), contest.rawValue)
        XCTAssertTrue(ContestRules.checkExchange(s, received: station.exchange, expected: station.exchange, callerCall: station.call).valid, contest.rawValue)
        return (s, station)
    }

    func testEveryContestGeneratedExchangeCanBeCopiedAndLogged() throws {
        for contest in ContestID.allCases {
            let call = [.allja,.acag].contains(contest) ? "JA1ABC" : contest == .arrldx ? "DL1ABC" : "K1ABC"
            var s = settings(contest)
            s.customCalls = [call]
            let game = ContestSimulator(settings: s)
            game.start()
            game.tick(6.0 * 512.0 / 11025.0)
            let st = try XCTUnwrap(game.pileup.first, contest.rawValue)
            let split = ContestRules.splitReceivedExchangeFields(st.exchange, contest: contest)
            let joined = ContestRules.joinReceivedExchangeFields(first: split.first, second: split.second)
            XCTAssertEqual(joined, st.exchange, contest.rawValue)
            XCTAssertTrue(ContestRules.isExchangeStructurallyValid(s, received: joined, expected: st.exchange), contest.rawValue)
            XCTAssertTrue(ContestRules.checkExchange(s, received: joined, expected: st.exchange, callerCall: st.call).valid, contest.rawValue)
            game.command(.saveOnly, call: st.call, exchange: joined)
            let row = try XCTUnwrap(game.log.first, contest.rawValue)
            XCTAssertTrue(row.exchangeErrors.isEmpty, contest.rawValue)
            XCTAssertEqual(row.expected, st.exchange, contest.rawValue)
            XCTAssertEqual(row.sent, ContestRules.sentExchange(s, ownSerial: 1), contest.rawValue)
            XCTAssertFalse(ContestRules.checkExchange(s, received: "WRONG", expected: st.exchange).valid, contest.rawValue)
        }
    }

    func testHistoryFieldsSurviveImportAndCallerGeneration() throws {
        let cases: [(ContestID, String, String, String)] = [
            (.cwt, "!!Order!!,Call,Name,Exch1\nK1ABC,JO,MA", "K1ABC", "JO MA"),
            (.arrldx, "!!Order!!,Call,Exch1\nDL1ABC,KW", "DL1ABC", "599 KW"),
            (.fieldday, "!!Order!!,Call,Exch1,Exch2\nK1ABC,1D,CT", "K1ABC", "1D CT"),
            (.allja, "!!Order!!,Call,Exch1\nJA1ABC,13L", "JA1ABC", "599 13L"),
            (.acag, "!!Order!!,Call,Exch1\nJA1ABC,010101P", "JA1ABC", "599 010101P"),
            (.iaru, "!!Order!!,Call,Sect\nK1ABC,ARRL", "K1ABC", "599 ARRL"),
            (.cqww, "!!Order!!,Call,CQZone\nK1ABC,4", "K1ABC", "599 4"),
            (.sst, "!!Order!!,Call,Name,Exch1\nK1ABC,JO,CT", "K1ABC", "JO CT"),
            (.naqp, "!!Order!!,Call,Name,State\nK1ABC,JO,CT", "K1ABC", "JO CT")
        ]
        for (contest, text, call, expected) in cases {
            let history = try HistoryImport.mrceHistory(text, contest: contest)
            let record = try XCTUnwrap(history.records[call])
            let (_, station) = try caller(contest, record)
            XCTAssertEqual(station.exchange, expected, contest.rawValue)
        }
        let reordered = try HistoryImport.mrceHistory("!!Order!!,Name,Exch1,Call\nJO,MA,K1ABC", contest: .cwt)
        XCTAssertEqual(reordered.records["K1ABC"]?.cwops, "MA")
    }

    func testARRL10LocationsSerialsAndMaritimeRegions() throws {
        for (call, state) in [("KH6ABC","HI"),("KL7ABC","AK"),("XE1ABC","DF"),("VE3ABC","ON")] {
            var record = HistoryRecord(call: call); record.state = state
            let (s, station) = try caller(.arrl10, record)
            XCTAssertEqual(station.exchange, "599 \(state)")
            XCTAssertEqual(ContestRules.score(s, station: station).multipliers, ["S:\(state)"])
            var home = settings(.arrl10, call: call)
            var profile = home.exchangeProfile(); profile.state = state; home.setExchangeProfile(profile)
            XCTAssertEqual(ContestRules.sentExchange(home, serial: 7), "5NN \(state)")
            XCTAssertNil(home.configurationError)
        }
        var maritime = HistoryRecord(call: "K1ABC/MM"); maritime.state = "3"
        let (s, station) = try caller(.arrl10, maritime)
        XCTAssertEqual(station.exchange, "599 3")
        XCTAssertEqual(ContestRules.score(s, station: station).multipliers, ["ITU:3"])
        var home = settings(.arrl10, call: "K1ABC/MM")
        var profile = home.exchangeProfile(); profile.state = "3"; home.setExchangeProfile(profile)
        XCTAssertNil(home.configurationError)
        XCTAssertEqual(ContestRules.initialOwnSerial(home), 1)
        XCTAssertEqual(ContestRules.sentExchange(home, serial: 9), "5NN 3")
        let dx = settings(.arrl10, call: "DL1ABC")
        XCTAssertEqual(ContestRules.sentExchange(dx, serial: 9), "5NN 9")
        XCTAssertTrue(ContestRules.checkExchange(dx, received: "599 TT9", expected: "599 009", callerCall: "DL1ABC").valid)
    }

    /// TContest.SaveEnteredExchToQso stores a DX caller's ARRL 10m serial with
    /// T, A and N reduced; Log.CheckExch2 reports a wrong one as a number error.
    func testARRL10LogsCutSerialAsDigitsAndNamesSerialErrors() throws {
        let home = settings(.arrl10, call: "K1ABC")
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "599 7T", callerCall: "DL1ABC"), "599 70")
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "599 A4N", callerCall: "DL1ABC"), "599 149")
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "7T", callerCall: "DL1ABC"), "70")
        // States, provinces and maritime regions are logged as typed.
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "599 TN", callerCall: "K4ABC"), "599 TN")
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "599 NT", callerCall: "VE3ABC"), "599 NT")
        XCTAssertEqual(ContestRules.loggedReceivedExchange(home, received: "599 3", callerCall: "K1ABC/MM"), "599 3")
        // Other contests are untouched.
        XCTAssertEqual(ContestRules.loggedReceivedExchange(settings(.cwt), received: "JOHN 1T", callerCall: "DL1ABC"), "JOHN 1T")

        XCTAssertEqual(ContestRules.checkExchange(home, received: "599 6B", expected: "599 66", callerCall: "DL1ABC").errors,
                       [DiagnosticText.serial])
        XCTAssertEqual(ContestRules.checkExchange(home, received: "599 MA", expected: "599 TN", callerCall: "K4ABC").errors,
                       [DiagnosticText.state])

        // Log.CheckExch2 gives the correction as format('%.3d', [TrueNR]).
        XCTAssertEqual(ContestRules.loggedExpectedExchange(home, expected: "599 66", errors: [DiagnosticText.serial]), "599 066")
        XCTAssertEqual(ContestRules.loggedExpectedExchange(home, expected: "599 1234", errors: [DiagnosticText.serial]), "599 1234")
        XCTAssertEqual(ContestRules.loggedExpectedExchange(home, expected: "599 66", errors: []), "599 66")
        XCTAssertEqual(ContestRules.loggedExpectedExchange(home, expected: "599 66", errors: [DiagnosticText.rst]), "599 66")
        XCTAssertEqual(ContestRules.loggedExpectedExchange(settings(.wpx), expected: "599 66", errors: [DiagnosticText.serial]), "599 66")

        var s = home
        s.customCalls = ["DL1ABC"]
        let game = ContestSimulator(settings: s)
        game.start()
        game.tick(6.0 * 512.0 / 11025.0)
        let st = try XCTUnwrap(game.pileup.first)
        let serial = try XCTUnwrap(st.exchange.split(separator: " ").last.map(String.init))
        let cut = serial.replacingOccurrences(of: "0", with: "T").replacingOccurrences(of: "9", with: "N")
        game.command(.saveOnly, call: st.call, exchange: "599 \(cut)")
        let row = try XCTUnwrap(game.log.first)
        XCTAssertEqual(row.received, st.exchange)
        XCTAssertEqual(row.expected, st.exchange)
        XCTAssertTrue(row.exchangeErrors.isEmpty)

        let wrongGame = ContestSimulator(settings: s)
        wrongGame.start()
        wrongGame.tick(6.0 * 512.0 / 11025.0)
        let wrong = try XCTUnwrap(wrongGame.pileup.first)
        let trueSerial = try XCTUnwrap(Int(try XCTUnwrap(wrong.exchange.split(separator: " ").last)))
        wrongGame.command(.saveOnly, call: wrong.call, exchange: "599 \(trueSerial == 1 ? 2 : 1)")
        let wrongRow = try XCTUnwrap(wrongGame.log.first)
        XCTAssertEqual(wrongRow.exchangeErrors, [DiagnosticText.serial])
        XCTAssertEqual(wrongRow.expected, "599 " + String(format: "%03d", trueSerial))
    }

    /// Each wrong field is named, and coded, as Log.CheckExch1 and CheckExch2
    /// name it in MRCE.
    func testWrongFieldIsNamedAsMRCENamesIt() {
        func code(_ contest: ContestID, _ received: String, _ expected: String, call: String = "", my: String = "VE3NEA") -> String {
            let errors = ContestRules.checkExchange(settings(contest, call: my), received: received, expected: expected, callerCall: call).errors
            let entry = QSOEntry(id: 1, at: 0, call: "K1ABC", copiedCall: "K1ABC", sent: "", received: received, expected: expected,
                                 correct: false, points: 0, multipliers: [], note: "", dupe: false, callError: false,
                                 exchangeErrors: errors, wpm: 25)
            return errors.isEmpty ? "OK" : entry.diagnosis.code
        }
        XCTAssertEqual(code(.wpx, "599 12", "599 13"), "NR")
        XCTAssertEqual(code(.hst, "599 12", "599 13"), "NR")
        XCTAssertEqual(code(.cqww, "599 4", "599 5"), "ZN")
        XCTAssertEqual(code(.cqww, "579 5", "599 5"), "RST")
        XCTAssertEqual(code(.arrldx, "599 MA", "599 ME", my: "DL1ABC"), "ST")
        XCTAssertEqual(code(.arrldx, "599 KW", "599 100"), "PWR")
        XCTAssertEqual(code(.arrl10, "599 MA", "599 ME", call: "K1ABC", my: "K1ZZ"), "ST")
        XCTAssertEqual(code(.arrl10, "599 12", "599 13", call: "DL1ABC", my: "K1ZZ"), "NR")
        XCTAssertEqual(code(.arrl10, "599 2", "599 3", call: "K1ABC/MM", my: "K1ZZ"), "ZN")
        XCTAssertEqual(code(.iaru, "599 7", "599 8"), "ZN")
        XCTAssertEqual(code(.iaru, "599 RAC", "599 ARRL"), "SOC")
        XCTAssertEqual(code(.allja, "599 11H", "599 10H"), "NR")
        XCTAssertEqual(code(.acag, "599 1003H", "599 1002H"), "NR")
        XCTAssertEqual(code(.fieldday, "2A CT", "3A CT"), "CL")
        XCTAssertEqual(code(.fieldday, "3A RI", "3A CT"), "SEC")
        XCTAssertEqual(code(.naqp, "JOE CT", "JO CT"), "NAME")
        XCTAssertEqual(code(.naqp, "JO RI", "JO CT"), "ST")
        XCTAssertEqual(code(.naqp, "JO DL", "JO"), "ST")
        XCTAssertEqual(code(.naqp, "JO DX", "JO"), "OK")
        XCTAssertEqual(code(.sst, "JO RI", "JO CT"), "QTH")
        XCTAssertEqual(code(.cwt, "JO 124", "JO 123"), "NR")
        XCTAssertEqual(code(.cwt, "JO RI", "JO CT"), "QTH")
        XCTAssertEqual(code(.sweepstakes, "12 B K1ABC 72 CT", "12 A K1ABC 72 CT"), "PREC")
        XCTAssertEqual(code(.sweepstakes, "12 A K1ABC 71 CT", "12 A K1ABC 72 CT"), "CHK")
        XCTAssertEqual(code(.sweepstakes, "12 A K1ABC 72 RI", "12 A K1ABC 72 CT"), "SEC")
        XCTAssertEqual(code(.pota, "599 MA", "599 ME"), "ST")
    }

    func testReportAndNumericComparisonAreContestSpecific() {
        for contest in ContestID.allCases where contest.definition.usesRST {
            let s = settings(contest)
            XCTAssertTrue(ContestRules.checkExchange(s, received: "599 123", expected: "599 123").valid, "\(contest)")
            // MRCE stores the report with StrToIntDef, so a cut report is an RST error.
            for rst in ["5NN","5N9","59N","ENN"] {
                XCTAssertEqual(ContestRules.checkExchange(s, received: "\(rst) 123", expected: "599 123").errors,
                               [DiagnosticText.rst], "\(contest): \(rst)")
            }
            XCTAssertFalse(ContestRules.checkExchange(s, received: "579 123", expected: "599 123").valid)
        }
        let ss = settings(.sweepstakes)
        XCTAssertTrue(ContestRules.checkExchange(ss, received: "599 A K1ABC 72 CT", expected: "599 A K1ABC 72 CT").valid)
        XCTAssertTrue(ContestRules.checkExchange(settings(.arrldx), received: "599 ATT", expected: "599 100").valid)
        XCTAssertFalse(ContestRules.checkExchange(settings(.iaru), received: "599 19", expected: "599 AN").valid)
        XCTAssertTrue(ContestRules.checkExchange(settings(.naqp), received: "JO DX", expected: "JO").valid)
        XCTAssertFalse(ContestRules.checkExchange(settings(.naqp), received: "JO CA", expected: "JO").valid)
    }

    func testIARUHQAndSSTLocationScoringMatchTransmittedExchange() throws {
        var hq = HistoryRecord(call: "K1ABC"); hq.society = "ARRL"
        let (s, station) = try caller(.iaru, hq)
        XCTAssertEqual(station.exchange, "599 ARRL")
        XCTAssertEqual(ContestRules.score(s, station: station).multipliers, ["HQ:ARRL"])
        XCTAssertEqual(ContestRules.score(s, station: station).points, 1)
        for (state, mult) in [("DX","DX:DL"),("EU","S:EU")] {
            var record = HistoryRecord(call: "DL1ABC"); record.name = "JO"; record.state = state
            let (s, station) = try caller(.sst, record)
            XCTAssertEqual(station.exchange, "JO \(state)")
            XCTAssertEqual(ContestRules.score(s, station: station).multipliers, [mult])
        }
        let dx = settings(.sst, call: "DL1ABC")
        XCTAssertEqual(ContestRules.sentExchange(dx, serial: 1), "BRUCE DX")
    }

    func testFieldDayDXAndSweepstakesEligibility() throws {
        let (_, dx) = try caller(.fieldday, HistoryRecord(call: "DL1ABC"))
        XCTAssertEqual(dx.section, "DX")
        XCTAssertEqual(ContestRules.sentExchange(settings(.fieldday, call: "DL1ABC"), serial: 1), "3A DX")
        var s = settings(.sweepstakes)
        s.customCalls = ["DL1ABC", "KH6ABC"]
        let game = ContestSimulator(settings: s)
        game.start()
        game.tick(6.0 * 512.0 / 11025.0)
        let station = try XCTUnwrap(game.pileup.first)
        XCTAssertEqual(station.call, "KH6ABC")
        XCTAssertEqual(station.section, "PAC")
        XCTAssertTrue(SweepstakesParser.parse(call: station.call, exchange: station.exchange).complete)
    }

    func testSweepstakesSectionsAndCutNumbers() {
        for section in ["OR","OK","NNY","NTX","SJV","WWA"] {
            let parsed = SweepstakesParser.parse(call: "K1ABC", exchange: "599 A K1ABC 70 \(section)")
            XCTAssertTrue(parsed.complete, section)
            XCTAssertEqual(parsed.serial, "599")
            XCTAssertEqual(parsed.check, "70")
            XCTAssertEqual(parsed.section, section)
        }
        // MRCE reads Sweepstakes numbers as digits: a cut check is not a check.
        let cut = SweepstakesParser.parse(call: "K1ABC", exchange: "599 A K1ABC 7T OR")
        XCTAssertFalse(cut.complete)
        XCTAssertEqual(cut.errors, ["Missing/Invalid Check"])
        XCTAssertEqual(SweepstakesParser.sections, Set(SweepstakesParser.orderedSections))
        XCTAssertEqual(SweepstakesParser.sections.count, 85)
        XCTAssertTrue(SweepstakesParser.sections.contains("TER"))
        XCTAssertFalse(SweepstakesParser.sections.contains("MAR"))
    }

    func testARRL10SectionImportUsesStateAndProvince() throws {
        let text = "cabrillo_id\tyear\tcall\tsection\tdxcc\nARRL-10\t2025\tK1ABC\tSJV\tK\nARRL-10\t2025\tVE3ABC\tONE\tVE"
        let history = try HistoryImport.arrl10TSV(text)
        XCTAssertEqual(history.records["K1ABC"]?.state, "CA")
        XCTAssertEqual(history.records["VE3ABC"]?.state, "ON")
    }

    func testEveryDefaultProfileIsValidAndEmptyRequiredFieldsFail() {
        for contest in ContestID.allCases {
            var s = settings(contest)
            XCTAssertNil(s.configurationError, contest.rawValue)
            var p = s.exchangeProfile()
            p.name = ""; p.state = ""; p.section = ""; p.fdClass = ""
            p.zoneText = ""; p.ituZoneText = ""; p.cwopsNumber = ""
            p.jaPrefecture = ""; p.jaCity = ""; p.jaPower = ""
            s.setExchangeProfile(p)
            if ![ContestID.wpx,.hst].contains(contest) {
                XCTAssertNotNil(s.configurationError, contest.rawValue)
            }
        }
    }
}
