import Foundation

/// Reads a day and time in everyday Spanish and returns the text without them.
/// «Reunión el miércoles a las 10» → title «Reunión», next Wednesday at 10:00.
/// Understands: hoy, mañana, pasado mañana, esta mañana / tarde / noche, the days of the week
/// (always the next one to come), «el 12», «el 12 de enero», «a las 5», «a las 5 y media»,
/// «a la una menos cuarto», «a las 17:30», «de la tarde», «a mediodía», «a medianoche».
enum SpanishDate {
    struct Result: Equatable {
        var title: String
        var date: Date
        var hasTime: Bool
    }

    private static let weekdays: [(String, Int)] = [
        ("lunes", 2), ("martes", 3), ("miércoles", 4), ("miercoles", 4),
        ("jueves", 5), ("viernes", 6), ("sábado", 7), ("sabado", 7), ("domingo", 1),
    ]
    private static let months: [(String, Int)] = [
        ("enero", 1), ("febrero", 2), ("marzo", 3), ("abril", 4), ("mayo", 5), ("junio", 6),
        ("julio", 7), ("agosto", 8), ("septiembre", 9), ("setiembre", 9), ("octubre", 10),
        ("noviembre", 11), ("diciembre", 12),
    ]

    /// «a las cinco» → «a las 5», «a la una» → «a la 1», «el doce de enero» → «el 12 de enero».
    static func numbersToDigits(_ text: String) -> String {
        let words = ["una": 1, "uno": 1, "dos": 2, "tres": 3, "cuatro": 4, "cinco": 5, "seis": 6, "siete": 7,
                     "ocho": 8, "nueve": 9, "diez": 10, "once": 11, "doce": 12, "trece": 13, "catorce": 14,
                     "quince": 15, "dieciséis": 16, "dieciseis": 16, "diecisiete": 17, "dieciocho": 18,
                     "diecinueve": 19, "veinte": 20, "veintiuno": 21, "veintidós": 22, "veintidos": 22,
                     "veintitrés": 23, "veintitres": 23, "veinticuatro": 24, "veinticinco": 25,
                     "treinta": 30, "treinta y uno": 31]
        var out = text
        for (word, n) in words.sorted(by: { $0.key.count > $1.key.count }) {
            // «el doce», «día doce»: only when a month or the end follows, so «el dos» in a sentence stays.
            let dateAfter = #"(?=\s*$|\s*[.,;:!?]|\s+de\s)"#
            for lead in ["el ", "día "] {
                out = out.replacingOccurrences(of: #"(?i)\b"# + lead + word + #"\b"# + dateAfter,
                                               with: lead + String(n), options: .regularExpression)
            }
            // «a las ocho tengo…»: a time, unless a plural noun follows («a las dos personas»).
            let timeWords = "y|de|del|en|menos|para|el|hoy|mañana|pasado|lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo"
            let notPlural = #"(?!\s+(?!(?:"# + timeWords + #")\b)\p{L}+s\b)"#
            for lead in ["a las ", "a la ", "las "] {
                out = out.replacingOccurrences(of: #"(?i)\b"# + lead + word + #"\b"# + notPlural,
                                               with: lead + String(n), options: .regularExpression)
            }
        }
        return out
    }

    static func parse(_ text: String, now: Date = Date()) -> Result? {
        let cal = Calendar(identifier: .gregorian)
        var title = " " + numbersToDigits(text) + " "
        var day: Date? = nil
        var hour: Int? = nil
        var minute = 0
        var ambiguousHour = false
        /// Midnight belongs to the end of the day: it is set on the next one.
        var midnight = false

        func cut(_ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let m = re.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
                  let r = Range(m.range, in: title) else { return nil }
            var groups: [String] = []
            for i in 0..<m.numberOfRanges {
                if let gr = Range(m.range(at: i), in: title) { groups.append(String(title[gr])) } else { groups.append("") }
            }
            title.replaceSubrange(r, with: " ")
            return groups
        }

        let today = cal.startOfDay(for: now)

        // Day words.
        if cut(#"\b(para |el )?pasado mañana\b"#) != nil {
            day = cal.date(byAdding: .day, value: 2, to: today)
        } else if cut(#"\b(para )?esta (mañana|tarde|noche)\b"#) != nil {
            day = today
        } else if cut(#"\b(para )?(?<!la )(?<!esta )mañana\b"#) != nil {
            day = cal.date(byAdding: .day, value: 1, to: today)
        } else if cut(#"\b(para )?hoy\b"#) != nil {
            day = today
        }

        // Weekdays: «el miércoles», «este viernes», «el próximo lunes», «el lunes que viene»: the
        // first one named, as a whole word. A capitalised «Domingo» with nothing before it, in the
        // middle of a sentence, is a person and stays in the title.
        if day == nil {
            let names = weekdays.map(\.0).joined(separator: "|")
            let pattern = #"\b(el |este |esta |para el |el próximo |el proximo |próximo |proximo )?("# + names + #")( que viene)?\b"#
            if let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(title.startIndex..., in: title)
                for m in re.matches(in: title, range: range) {
                    guard let word = Range(m.range(at: 2), in: title) else { continue }
                    let qualified = m.range(at: 1).location != NSNotFound && m.range(at: 1).length > 0
                    let atStart = title[..<word.lowerBound].trimmingCharacters(in: .whitespaces).isEmpty
                    if !qualified, !atStart, title[word].first?.isUppercase == true { continue }
                    let name = title[word].lowercased()
                    guard let weekday = weekdays.first(where: { $0.0 == name })?.1,
                          let whole = Range(m.range, in: title) else { continue }
                    title.replaceSubrange(whole, with: " ")
                    var candidate = cal.nextDate(after: today.addingTimeInterval(-1), matching: DateComponents(weekday: weekday),
                                                 matchingPolicy: .nextTime) ?? today
                    if cal.isDate(candidate, inSameDayAs: today) { candidate = cal.date(byAdding: .day, value: 7, to: candidate)! }
                    day = candidate
                    break
                }
            }
        }

        // «el 12 de enero», «12 de enero», «el 12».
        if day == nil {
            let monthNames = months.map(\.0).joined(separator: "|")
            if let g = cut(#"\b(el |para el )?(\d{1,2}) de ("# + monthNames + #")\b"#), let d = Int(g[2]) {
                let m = months.first { $0.0 == g[3].lowercased() }?.1 ?? cal.component(.month, from: now)
                var comps = DateComponents(year: cal.component(.year, from: now), month: m, day: d)
                if let candidate = cal.date(from: comps), candidate < today {
                    comps.year! += 1
                }
                day = cal.date(from: comps)
            } else if let g = cut(#"\b(el |para el )(\d{1,2})\b(?! de la)(?!:)"#), let d = Int(g[2]), (1...31).contains(d) {
                var comps = cal.dateComponents([.year, .month], from: now)
                comps.day = d
                if let candidate = cal.date(from: comps), candidate < today {
                    comps.month! += 1
                }
                day = cal.date(from: comps)
            }
        }

        // Time.
        if cut(#"\b(a |al )?mediod[ií]a\b"#) != nil {
            hour = 12
        } else if cut(#"\b(a |a la )?medianoche\b"#) != nil {
            hour = 0; midnight = true
        } else if let g = cut(#"\ba las? (\d{1,2})(?:[:.](\d{2}))?( y media| y cuarto| menos cuarto)?( de la mañana| de la tarde| de la noche| en punto| am| pm| h)?\b"#),
                  var h = Int(g[1]), h <= 24, (Int(g[2]) ?? 0) < 60 {
            minute = Int(g[2]) ?? 0
            let quarterTo = g[3].trimmingCharacters(in: .whitespaces) == "menos cuarto"
            switch g[3].trimmingCharacters(in: .whitespaces) {
            case "y media": minute = 30
            case "y cuarto": minute = 15
            case "menos cuarto": minute = 45
            default: break
            }
            // Morning or afternoon is decided on the hour said («la una menos cuarto» is about one).
            let part = g[4].trimmingCharacters(in: .whitespaces)
            if part == "de la noche", h == 12 { h = 0; midnight = true }        // «a las 12 de la noche»
            else if ["de la tarde", "de la noche", "pm"].contains(part), h < 12 { h += 12 }
            else if part.isEmpty, h >= 1, h <= 7 { h += 12 } // «a las 5» means the afternoon
            if h == 24 { h = 0; midnight = true }
            // «a las 8», «8:00» or «8 h» could be 20:00 (but «08:00» is clearly morning).
            ambiguousHour = (part.isEmpty || part == "h") && (8...10).contains(h) && !g[1].hasPrefix("0")
            if quarterTo {
                if h == 0 { h = 23; midnight = false } else { h -= 1 }
            }
            hour = h
        }

        guard day != nil || hour != nil else { return nil }
        // «a las 8» said in the afternoon of the same day means 20:00, not this morning.
        if ambiguousHour, let h = hour, cal.isDate(day ?? today, inSameDayAs: today),
           let morning = cal.date(bySettingHour: h, minute: minute, second: 0, of: today), morning < now {
            hour = h + 12
        }
        var base = day ?? today
        if midnight {
            base = cal.date(byAdding: .day, value: 1, to: base)! // midnight closes the day named
        } else if day == nil, let hour, let at = cal.date(bySettingHour: hour, minute: minute, second: 0, of: today), at < now {
            base = cal.date(byAdding: .day, value: 1, to: today)! // a time already gone today means tomorrow
        }
        let date = hour.flatMap { cal.date(bySettingHour: $0, minute: minute, second: 0, of: base) } ?? base

        // Tidy the title: drop fillers left around the cut-outs.
        var clean = title.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for filler in [#"^\s*(tengo|hay|apunta|apúntame|recuérdame|recuerdame|pon)( que)?( una| un)?\s+"#,
                       #"\s+(el|la|a|para|de)\s*$"#] {
            clean = clean.replacingOccurrences(of: filler, with: "", options: [.regularExpression, .caseInsensitive])
        }
        clean = clean.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if clean.isEmpty { clean = text }
        return Result(title: clean.prefix(1).uppercased() + clean.dropFirst(), date: date, hasTime: hour != nil)
    }
}
