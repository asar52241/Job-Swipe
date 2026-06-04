import Foundation

typealias JobDetail = SuperJobVacancy

struct JobSearchResponse: Decodable {
    let items: [SuperJobVacancy]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int

    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }

    init(items: [SuperJobVacancy], found: Int, pages: Int, page: Int, perPage: Int) {
        self.items = items
        self.found = found
        self.pages = pages
        self.page = page
        self.perPage = perPage
    }

    init(listResponse: SuperJobListResponse<SuperJobVacancy>, page: Int, perPage: Int) {
        self.items = listResponse.objects
        self.found = listResponse.total
        self.pages = listResponse.more ? page + 2 : page + 1
        self.page = page
        self.perPage = perPage
    }
}

struct SuperJobListResponse<T: Decodable>: Decodable {
    let objects: [T]
    let total: Int
    let more: Bool

    enum CodingKeys: String, CodingKey {
        case objects
        case total
        case more
    }

    init(objects: [T], total: Int, more: Bool) {
        self.objects = objects
        self.total = total
        self.more = more
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        objects = try container.decode([T].self, forKey: .objects)
        total = (try container.decodeFlexibleIntIfPresent(forKey: .total)) ?? objects.count
        more = (try container.decodeFlexibleBoolIfPresent(forKey: .more)) ?? false
    }
}

struct SuperJobNamedItem: Decodable, Equatable, Hashable {
    let id: String
    let title: String

    var name: String { title }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case name
    }

    init(id: String, title: String) {
        self.id = id
        self.title = title
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleString(forKey: .id)
        title = (try? container.decode(String.self, forKey: .title)) ??
            (try? container.decode(String.self, forKey: .name)) ??
            ""
    }
}

struct SuperJobTown: Decodable, Equatable, Hashable {
    let id: String
    let title: String

    var name: String { title }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case name
    }

    init(id: String, title: String) {
        self.id = id
        self.title = title
    }

    init(from decoder: Decoder) throws {
        if let stringValue = try? decoder.singleValueContainer().decode(String.self) {
            id = ""
            title = stringValue
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decodeFlexibleString(forKey: .id)) ?? ""
        title = (try? container.decode(String.self, forKey: .title)) ??
            (try? container.decode(String.self, forKey: .name)) ??
            ""
    }
}

struct SuperJobClient: Decodable, Equatable {
    let linkLogo: String?
    let linkLogoSmall: String?

    enum CodingKeys: String, CodingKey {
        case linkLogo = "link_logo"
        case linkLogoSmall = "link_logo_small"
    }

    init(linkLogo: String? = nil, linkLogoSmall: String? = nil) {
        self.linkLogo = linkLogo
        self.linkLogoSmall = linkLogoSmall
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        linkLogo = try? container.decodeIfPresent(String.self, forKey: .linkLogo)
        linkLogoSmall = try? container.decodeIfPresent(String.self, forKey: .linkLogoSmall)
    }
}

struct SuperJobVacancy: Decodable, Identifiable, Equatable {
    let id: String
    let profession: String
    let firmName: String?
    let town: SuperJobTown?
    let paymentFrom: Int?
    let paymentTo: Int?
    let payment: Int?
    let currency: String?
    let agreement: Bool?
    let work: String?
    let candidat: String?
    let firmActivity: String?
    let clientLogo: String?
    let client: SuperJobClient?
    let link: String?
    let datePublished: Int?
    let typeOfWork: SuperJobNamedItem?
    let placeOfWork: SuperJobNamedItem?
    let experience: SuperJobNamedItem?
    let metro: [SuperJobNamedItem]?
    let alreadySentOnVacancy: Bool?
    let favorite: Bool?
    let isArchive: Bool?
    let isStorage: Bool?
    let externalUrl: String?
    let catalogues: [SuperJobCatalogue]?

    /// SuperJob specialization IDs usable as the `catalogues` search filter.
    /// Prefers leaf position IDs (most precise); falls back to top-level
    /// catalogue IDs. Returns strings for direct use as query values.
    var specializationIds: [String] {
        guard let catalogues else { return [] }
        let leaves = catalogues.flatMap { $0.positions?.compactMap { $0.id } ?? [] }
        let ids = leaves.isEmpty ? catalogues.compactMap { $0.id } : leaves
        return Array(Set(ids)).map(String.init)
    }

    var logoUrl: String? {
        if let logo = clientLogo, isLikelyLogoUrl(logo) { return logo }
        if let nested = client?.linkLogo, isLikelyLogoUrl(nested) { return nested }
        if let nestedSmall = client?.linkLogoSmall, isLikelyLogoUrl(nestedSmall) { return nestedSmall }
        return nil
    }

    private func isLikelyLogoUrl(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "0" else { return false }
        return trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("//")
    }

    enum CodingKeys: String, CodingKey {
        case id
        case profession
        case firmName = "firm_name"
        case town
        case paymentFrom = "payment_from"
        case paymentTo = "payment_to"
        case payment
        case currency
        case agreement
        case work
        case candidat
        case firmActivity = "firm_activity"
        case clientLogo = "client_logo"
        case client
        case link
        case datePublished = "date_published"
        case typeOfWork = "type_of_work"
        case placeOfWork = "place_of_work"
        case experience
        case metro
        case alreadySentOnVacancy = "already_sent_on_vacancy"
        case favorite
        case isArchive = "is_archive"
        case isStorage = "is_storage"
        case externalUrl = "external_url"
        case catalogues
    }

    init(
        id: String,
        profession: String,
        firmName: String? = nil,
        town: SuperJobTown? = nil,
        paymentFrom: Int? = nil,
        paymentTo: Int? = nil,
        payment: Int? = nil,
        currency: String? = nil,
        agreement: Bool? = nil,
        work: String? = nil,
        candidat: String? = nil,
        firmActivity: String? = nil,
        clientLogo: String? = nil,
        client: SuperJobClient? = nil,
        link: String? = nil,
        datePublished: Int? = nil,
        typeOfWork: SuperJobNamedItem? = nil,
        placeOfWork: SuperJobNamedItem? = nil,
        experience: SuperJobNamedItem? = nil,
        metro: [SuperJobNamedItem]? = nil,
        alreadySentOnVacancy: Bool? = nil,
        favorite: Bool? = nil,
        isArchive: Bool? = nil,
        isStorage: Bool? = nil,
        externalUrl: String? = nil,
        catalogues: [SuperJobCatalogue]? = nil
    ) {
        self.id = id
        self.profession = profession
        self.firmName = firmName
        self.town = town
        self.paymentFrom = paymentFrom
        self.paymentTo = paymentTo
        self.payment = payment
        self.currency = currency
        self.agreement = agreement
        self.work = work
        self.candidat = candidat
        self.firmActivity = firmActivity
        self.clientLogo = clientLogo
        self.client = client
        self.link = link
        self.datePublished = datePublished
        self.typeOfWork = typeOfWork
        self.placeOfWork = placeOfWork
        self.experience = experience
        self.metro = metro
        self.alreadySentOnVacancy = alreadySentOnVacancy
        self.favorite = favorite
        self.isArchive = isArchive
        self.isStorage = isStorage
        self.externalUrl = externalUrl
        self.catalogues = catalogues
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleString(forKey: .id)
        profession = (try? container.decode(String.self, forKey: .profession)) ?? "Без названия"
        firmName = try? container.decodeIfPresent(String.self, forKey: .firmName)
        town = try? container.decodeIfPresent(SuperJobTown.self, forKey: .town)
        paymentFrom = try container.decodeFlexibleIntIfPresent(forKey: .paymentFrom)
        paymentTo = try container.decodeFlexibleIntIfPresent(forKey: .paymentTo)
        payment = try container.decodeFlexibleIntIfPresent(forKey: .payment)
        currency = try? container.decodeIfPresent(String.self, forKey: .currency)
        agreement = try container.decodeFlexibleBoolIfPresent(forKey: .agreement)
        work = try? container.decodeIfPresent(String.self, forKey: .work)
        candidat = try? container.decodeIfPresent(String.self, forKey: .candidat)
        firmActivity = try? container.decodeIfPresent(String.self, forKey: .firmActivity)
        clientLogo = try? container.decodeIfPresent(String.self, forKey: .clientLogo)
        client = try? container.decodeIfPresent(SuperJobClient.self, forKey: .client)
        link = try? container.decodeIfPresent(String.self, forKey: .link)
        datePublished = try container.decodeFlexibleIntIfPresent(forKey: .datePublished)
        typeOfWork = try? container.decodeIfPresent(SuperJobNamedItem.self, forKey: .typeOfWork)
        placeOfWork = try? container.decodeIfPresent(SuperJobNamedItem.self, forKey: .placeOfWork)
        experience = try? container.decodeIfPresent(SuperJobNamedItem.self, forKey: .experience)
        metro = try? container.decodeIfPresent([SuperJobNamedItem].self, forKey: .metro)
        alreadySentOnVacancy = try container.decodeFlexibleBoolIfPresent(forKey: .alreadySentOnVacancy)
        favorite = try container.decodeFlexibleBoolIfPresent(forKey: .favorite)
        isArchive = try container.decodeFlexibleBoolIfPresent(forKey: .isArchive)
        isStorage = try container.decodeFlexibleBoolIfPresent(forKey: .isStorage)
        externalUrl = (try? container.decodeIfPresent(String.self, forKey: .externalUrl))
            .flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        catalogues = try? container.decodeIfPresent([SuperJobCatalogue].self, forKey: .catalogues)
    }
}

/// A SuperJob vacancy specialization category. The `catalogues` filter on
/// `/2.0/vacancies/` accepts either the top-level catalogue ID or a leaf
/// position ID; we decode both and prefer the leaves (see `specializationIds`).
struct SuperJobCatalogue: Decodable, Equatable {
    let id: Int?
    let positions: [SuperJobCataloguePosition]?

    enum CodingKeys: String, CodingKey {
        case id
        case positions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleIntIfPresent(forKey: .id)
        positions = try? container.decodeIfPresent([SuperJobCataloguePosition].self, forKey: .positions)
    }
}

struct SuperJobCataloguePosition: Decodable, Equatable {
    let id: Int?

    enum CodingKeys: String, CodingKey {
        case id
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleIntIfPresent(forKey: .id)
    }
}

struct SuperJobApplyResponse: Codable, Equatable {
    let result: Bool

    enum CodingKeys: String, CodingKey {
        case result
    }

    init(result: Bool) {
        self.result = result
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        result = (try container.decodeFlexibleBoolIfPresent(forKey: .result)) ?? false
    }
}

extension KeyedDecodingContainer {
    func decodeFlexibleString(forKey key: Key) throws -> String {
        if let string = try? decode(String.self, forKey: key) {
            return string
        }
        if let int = try? decode(Int.self, forKey: key) {
            return String(int)
        }
        if let double = try? decode(Double.self, forKey: key) {
            return String(Int(double))
        }
        throw DecodingError.typeMismatch(
            String.self,
            DecodingError.Context(codingPath: codingPath + [key], debugDescription: "Expected String or number")
        )
    }

    func decodeFlexibleStringIfPresent(forKey key: Key) throws -> String? {
        if (try? decodeNil(forKey: key)) == true {
            return nil
        }
        return try? decodeFlexibleString(forKey: key)
    }

    func decodeFlexibleIntIfPresent(forKey key: Key) throws -> Int? {
        if (try? decodeNil(forKey: key)) == true {
            return nil
        }
        if let int = try? decode(Int.self, forKey: key) {
            return int
        }
        if let string = try? decode(String.self, forKey: key),
           let int = Int(string) {
            return int
        }
        if let double = try? decode(Double.self, forKey: key) {
            return Int(double)
        }
        return nil
    }

    func decodeFlexibleBoolIfPresent(forKey key: Key) throws -> Bool? {
        if (try? decodeNil(forKey: key)) == true {
            return nil
        }
        if let bool = try? decode(Bool.self, forKey: key) {
            return bool
        }
        if let int = try? decode(Int.self, forKey: key) {
            return int != 0
        }
        if let string = try? decode(String.self, forKey: key) {
            let normalized = string.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["1", "true", "yes"].contains(normalized) {
                return true
            }
            if ["0", "false", "no"].contains(normalized) {
                return false
            }
        }
        return nil
    }
}
