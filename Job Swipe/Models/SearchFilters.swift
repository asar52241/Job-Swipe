import Foundation

struct SearchFilters: Equatable {
    var keyword: String = ""
    var onlyInTitle: Bool = false
    var excludeWords: String = ""
    var salaryFrom: String = ""
    var hideSalaryless: Bool = false
    var employmentTypes: Set<Int> = []   // type_of_work API param
    var scheduleTypes: Set<Int> = []     // UI display only
    var workFormats: Set<Int> = []       // place_of_work API param
    var partTimeTypes: Set<Int> = []     // UI display only
    var additionalFlags: Set<String> = [] // UI display only
    var companyName: String = ""
    var drivingLicenses: Set<String> = [] // drive API param (A/B/C/D/E)
    var foreignLanguage: String = ""      // language API param

    var isActive: Bool {
        !keyword.isEmpty || onlyInTitle || !excludeWords.isEmpty ||
        !salaryFrom.isEmpty || hideSalaryless || !employmentTypes.isEmpty ||
        !scheduleTypes.isEmpty || !workFormats.isEmpty || !partTimeTypes.isEmpty ||
        !additionalFlags.isEmpty || !companyName.isEmpty ||
        !drivingLicenses.isEmpty || !foreignLanguage.isEmpty
    }

    mutating func clear() { self = SearchFilters() }
}
