//
//  Job_SwipeTests.swift
//  Job SwipeTests
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Testing
import Foundation
@testable import Job_Swipe

@MainActor
struct Job_SwipeTests {

    // MARK: - SuperJob Decoding Tests

    @Test("SuperJob vacancies list decodes and maps pagination")
    func superJobVacanciesListDecodesAndPaginates() throws {
        let json = """
        {
          "objects": [
            {
              "id": 123,
              "profession": "iOS Developer",
              "firm_name": "Acme",
              "town": { "id": 4, "title": "Москва" },
              "payment_from": "100000",
              "payment_to": 200000,
              "currency": "rub",
              "agreement": 0,
              "work": "<ul><li>Build apps</li><li>Ship features</li></ul>",
              "candidat": "<ul><li>Swift</li><li>UIKit</li></ul>",
              "client_logo": "https://example.com/logo.png",
              "link": "https://www.superjob.ru/vakansii/123.html",
              "date_published": "1710000000"
            }
          ],
          "total": "42",
          "more": 1
        }
        """

        let list = try decode(SuperJobListResponse<SuperJobVacancy>.self, from: json)
        let response = JobSearchResponse(listResponse: list, page: 0, perPage: 20)
        let job = JobDataAdapter.shared.convertSuperJobVacancy(response.items[0])

        #expect(response.found == 42)
        #expect(response.pages == 2)
        #expect(job.title == "iOS Developer")
        #expect(job.company == "Acme")
        #expect(job.location == "Москва")
        #expect(job.salary == "100 000 - 200 000 ₽")
        #expect(job.requirements == ["Swift", "UIKit"])
    }

    @Test("Job adapter extracts requirements from structured vacancy text")
    func jobAdapterExtractsRequirementsFromStructuredVacancyText() throws {
        let structuredText = """
        <p><strong>О компании:</strong> В Tiffany & Co. радость лежит в основе всего, что мы делаем.</p>
        <p><strong>О роли:</strong> Менеджер формирует визуальные стандарты бренда.</p>
        <p><strong>Ключевые обязанности:</strong></p>
        <ul>
          <li>Управление созданием и соблюдением глобальных стандартов визуального мерчандайзинга</li>
          <li>Разработка обучающих программ для розничных команд</li>
        </ul>
        <p><strong>Требования:</strong></p>
        <ul>
          <li>Опыт в визуальном мерчандайзинге премиального бренда</li>
          <li>Уверенный английский язык</li>
        </ul>
        <p><strong>Мы предлагаем:</strong> Официальное оформление и ДМС.</p>
        """

        let vacancy = SuperJobVacancy(
            id: "structured",
            profession: "Менеджер по визуальному мерчандайзингу",
            candidat: structuredText
        )

        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(job.requirements == [
            "Опыт в визуальном мерчандайзинге премиального бренда",
            "Уверенный английский язык"
        ])
        #expect(job.responsibilities == [
            "Управление созданием и соблюдением глобальных стандартов визуального мерчандайзинга",
            "Разработка обучающих программ для розничных команд"
        ])
        #expect(!job.requirements.joined(separator: " ").contains("О компании"))
        #expect(!job.requirements.joined(separator: " ").contains("О роли"))
    }

    @Test("Job adapter extracts line-heading requirements")
    func jobAdapterExtractsLineHeadingRequirements() throws {
        let structuredText = """
        О компании
        Мы ищем любознательных, амбициозных людей, готовых мыслить масштабно.
        О роли
        Стажер присоединится к команде Amazon Flex.
        Основные обязанности
        Стратегия и консультирование бизнес-партнеров.
        Участие в проектах улучшения процессов.
        Типичный день
        Встречи с наставником и командой.
        Базовые требования
        На момент подачи заявки вы обучаетесь на предпоследнем курсе бакалавриата.
        Способность взаимодействовать с кросс-функциональными командами.
        Предпочтительные требования
        Английский язык на уровне Upper-Intermediate.
        """

        let vacancy = SuperJobVacancy(
            id: "line-headings",
            profession: "Стажер по управлению программами",
            candidat: structuredText
        )

        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(job.requirements == [
            "На момент подачи заявки вы обучаетесь на предпоследнем курсе бакалавриата.",
            "Способность взаимодействовать с кросс-функциональными командами.",
            "Английский язык на уровне Upper-Intermediate."
        ])
        #expect(job.responsibilities == [
            "Стратегия и консультирование бизнес-партнеров.",
            "Участие в проектах улучшения процессов."
        ])
        #expect(!job.requirements.joined(separator: " ").contains("О компании"))
        #expect(!job.requirements.joined(separator: " ").contains("О роли"))
        #expect(!job.requirements.joined(separator: " ").contains("Типичный день"))
    }

    @Test("Job adapter splits combined SuperJob candidat text")
    func jobAdapterSplitsCombinedSuperJobCandidatText() throws {
        let combinedText = """
        Группа «Самолет» — ведущий российский застройщик и работодатель в строительной отрасли, основанный в 2012 году.
        Чем предстоит заниматься:
        • Исследование рынка недвижимости
        • Анализ данных и способность самостоятельно выявить тренды
        Что для этого понадобится:
        • Опыт работы в девелоперской компании более 3 лет
        • Опыт управления командой
        Что мы предлагаем для комфортной работы:
        • Оформление по ТК РФ
        Наши ценности:
        • Команда и клиент
        """

        let vacancy = SuperJobVacancy(
            id: "combined-superjob",
            profession: "Ведущий маркетолог-аналитик",
            firmName: "Самолет",
            candidat: combinedText,
            firmActivity: "Строительство и недвижимость."
        )

        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(job.description.isEmpty)
        #expect(job.responsibilities == [
            "Исследование рынка недвижимости",
            "Анализ данных и способность самостоятельно выявить тренды"
        ])
        #expect(job.requirements == [
            "Опыт работы в девелоперской компании более 3 лет",
            "Опыт управления командой"
        ])
        #expect(job.companyDescription.contains("Группа «Самолет»"))
        #expect(job.companyDescription.contains("Строительство и недвижимость."))
        #expect(!job.description.contains("Чем предстоит заниматься"))
        #expect(!job.description.contains("Что для этого понадобится"))
        #expect(!job.responsibilities.joined(separator: " ").contains("Опыт работы"))
        #expect(!job.requirements.joined(separator: " ").contains("Оформление по ТК РФ"))
    }

    @Test("Job adapter treats skills and experience headings as requirements")
    func jobAdapterTreatsSkillsAndExperienceHeadingsAsRequirements() throws {
        let combinedText = """
        Навыки
        · Экспертиза в области управленческого и бухгалтерского учета:
        o Понимание основных областей РСБУ
        · Экспертиза в технической части:
        o Понимание архитектуры платформы 1С
        Опыт
        Опыт руководства в успешном проекте миграции учета на платформу 1С.
        Практический опыт постановки учета одного из ключевых блоков в 1С.

        Условия:
        Офис рядом с м. Бауманская. Рабочий график: пятидневная рабочая неделя.
        """

        let vacancy = SuperJobVacancy(
            id: "skills-experience",
            profession: "Бизнес-аналитик",
            firmName: "Новая перевозочная компания",
            candidat: combinedText
        )

        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(job.description.isEmpty)
        #expect(job.requirements == [
            "Экспертиза в области управленческого и бухгалтерского учета:",
            "Понимание основных областей РСБУ",
            "Экспертиза в технической части:",
            "Понимание архитектуры платформы 1С",
            "Опыт руководства в успешном проекте миграции учета на платформу 1С.",
            "Практический опыт постановки учета одного из ключевых блоков в 1С."
        ])
        #expect(!job.requirements.joined(separator: " ").contains("Условия"))
        #expect(!job.requirements.joined(separator: " ").contains("Бауманская"))
    }

    @Test("Job adapter keeps role intro in description")
    func jobAdapterKeepsRoleIntroInDescription() throws {
        let combinedText = """
        Команда М.Видео-Эльдорадо приглашает Вас присоединиться к нам в роли Категорийного менеджера по категории "Мебель".

        КОГДА ВЫ С НАМИ:
        • Для Вас открыта возможность работать в стабильной компании.
        • Ваш график 5/2 с 10:00 до 19:00.

        ПРЕДСТОЯЩИЕ ЗАДАЧИ:
        • Формировать и реализовывать стратегии товарной категории.
        • Проводить аналитику для определения оптимальных ценовых стратегий.

        ДЛЯ НАС ЦЕННО:
        • Релевантный опыт работы от 3-х лет.
        • Уверенное владение MS Excel и MS Power Point.
        """

        let vacancy = SuperJobVacancy(
            id: "role-intro",
            profession: "Категорийный менеджер",
            firmName: "М.Видео-Эльдорадо",
            candidat: combinedText,
            firmActivity: "Группа «М. Видео-Эльдорадо» — лидер среди розничных сетей."
        )

        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(job.description == "Команда М.Видео-Эльдорадо приглашает Вас присоединиться к нам в роли Категорийного менеджера по категории \"Мебель\".")
        #expect(job.responsibilities == [
            "Формировать и реализовывать стратегии товарной категории.",
            "Проводить аналитику для определения оптимальных ценовых стратегий."
        ])
        #expect(job.requirements == [
            "Релевантный опыт работы от 3-х лет.",
            "Уверенное владение MS Excel и MS Power Point."
        ])
        #expect(!job.description.contains("КОГДА ВЫ С НАМИ"))
        #expect(!job.requirements.joined(separator: " ").contains("Ваш график"))
        #expect(job.companyDescription.contains("Группа «М. Видео-Эльдорадо»"))
    }

    @Test("SuperJob vacancy detail decodes flexible fields")
    func superJobVacancyDetailDecodesFlexibleFields() throws {
        let json = """
        {
          "id": "321",
          "profession": "Product Designer",
          "firm_name": "Studio",
          "town": "Санкт-Петербург",
          "payment": "150000",
          "currency": "rub",
          "agreement": false,
          "work": "Проектировать интерфейсы",
          "candidat": "Figma"
        }
        """

        let vacancy = try decode(SuperJobVacancy.self, from: json)
        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)

        #expect(vacancy.id == "321")
        #expect(vacancy.town?.title == "Санкт-Петербург")
        #expect(job.salary == "150 000 ₽")
    }

    @Test("SuperJob user CV list decodes id_cv")
    func superJobUserCVListDecodes() throws {
        let json = """
        {
          "objects": [
            {
              "id_cv": 888,
              "last_profession": "iOS Engineer",
              "date_last_modified": 1710000100,
              "link": "https://www.superjob.ru/resume/888.html",
              "published": { "id": 1, "title": "Опубликовано" },
              "town": { "id": 4, "title": "Москва" },
              "experience": { "id": 3, "title": "3 года" }
            }
          ],
          "total": 1,
          "more": false
        }
        """

        let list = try decode(SuperJobListResponse<Resume>.self, from: json)
        let response = ResumeListResponse(listResponse: list, page: 0, perPage: 20)
        let resume = try #require(response.items.first)

        #expect(resume.id == "888")
        #expect(resume.title == "iOS Engineer")
        #expect(resume.status?.id == "published")
        #expect(resume.isPublished == true)
        #expect(response.pages == 1)
    }

    @Test("SuperJob messages history decodes and maps statuses")
    func superJobMessagesHistoryDecodesAndMapsStatus() throws {
        let json = """
        {
          "objects": [
            {
              "id_vacancy": 25980000,
              "vacancy": {
                "id": 25980000,
                "profession": "iOS Developer",
                "firm_name": "Acme",
                "town": { "id": 4, "title": "Москва" },
                "payment_from": 100000,
                "payment_to": 180000,
                "currency": "rub"
              },
              "id_resume": "888",
              "firm_name": "Acme",
              "date_sent": "1710000200",
              "position_name": "iOS Developer",
              "status_text": "приглашение",
              "status": 0,
              "new": "0"
            }
          ],
          "total": 1,
          "more": false
        }
        """

        let list = try decode(SuperJobListResponse<SuperJobApplication>.self, from: json)
        let application = try #require(list.objects.first)
        let mappedStatus = ApplicationStatus.fromSuperJob(
            status: application.status,
            statusText: application.statusText,
            hasResponse: false
        )

        #expect(application.vacancyId == 25980000)
        #expect(application.resumeId == 888)
        #expect(application.dateSent == 1_710_000_200)
        #expect(application.statusIndicatesResponse == true)
        #expect(mappedStatus == .invited)
    }

    @Test("SuperJob send CV success and error decode")
    func superJobSendCVSuccessAndErrorDecode() throws {
        let success = try decode(SuperJobApplyResponse.self, from: #"{"result":1}"#)
        let error = try decode(SuperJobErrorResponse.self, from: #"{"error":{"code":403,"message":"Вакансия переведена в архив"}}"#)

        #expect(success.result == true)
        #expect(error.error.code == 403)
        #expect(error.error.message == "Вакансия переведена в архив")
        #expect(APIError.resumeRequired.localizedDescription == "Выберите резюме SuperJob в профиле, чтобы отправлять отклики.")
    }

    @Test("SuperJob salary adapter handles agreement and rub")
    func superJobSalaryAdapterFormatsAgreementAndRub() {
        let rangeVacancy = SuperJobVacancy(
            id: "1",
            profession: "iOS Developer",
            paymentFrom: 100000,
            paymentTo: 180000,
            currency: "rub",
            agreement: false
        )
        let agreementVacancy = SuperJobVacancy(
            id: "2",
            profession: "Designer",
            paymentFrom: 0,
            paymentTo: 0,
            currency: "rub",
            agreement: true
        )

        #expect(JobDataAdapter.shared.convertSuperJobVacancy(rangeVacancy).salary == "100 000 - 180 000 ₽")
        #expect(JobDataAdapter.shared.convertSuperJobVacancy(agreementVacancy).salary == "По договоренности")
    }
    
    // MARK: - Job Loading Tests
    
    @Test("JobViewModel requires authentication")
    func jobViewModelRequiresAuthentication() async throws {
        let viewModel = makeUnauthenticatedJobViewModel()
        
        #expect(viewModel.jobs.isEmpty, "Jobs should be empty initially")
        #expect(!viewModel.isLoading, "Should not be loading initially")
        #expect(!viewModel.isAuthenticated, "Should not be authenticated initially")
        
        viewModel.loadJobs()

        #expect(viewModel.jobs.isEmpty, "Jobs should remain empty without authentication")
        #expect(viewModel.errorMessage != nil, "Should have error message about authentication")
        #expect(!viewModel.isLoading, "Should not be loading after completion")
    }
    
    @Test("JobViewModel handles initial state correctly")
    func jobViewModelInitialState() async throws {
        let viewModel = makeUnauthenticatedJobViewModel()
        
        #expect(viewModel.jobs.isEmpty, "Jobs should be empty initially")
        #expect(!viewModel.isLoading, "Should not be loading initially")
        #expect(!viewModel.hasJobs, "hasJobs should return false initially")
        #expect(viewModel.jobCount == 0, "Job count should be 0 initially")
        #expect(viewModel.currentPage == 0, "Current page should be 0 initially")
        #expect(viewModel.hasMoreJobs, "hasMoreJobs should be true initially")
    }
    
    @Test("JobViewModel utility methods handle empty state")
    func jobViewModelUtilityMethods() async throws {
        let viewModel = makeUnauthenticatedJobViewModel()
        
        // Test job access by index with empty array
        let firstJob = viewModel.job(at: 0)
        #expect(firstJob == nil, "Should return nil for index in empty array")
        
        let invalidJob = viewModel.job(at: 999)
        #expect(invalidJob == nil, "Should return nil for invalid index")
        
        // Test job access by ID with empty array
        let jobById = viewModel.job(withId: "job-002")
        #expect(jobById == nil, "Should return nil when no jobs loaded")
        
        let invalidJobById = viewModel.job(withId: "invalid-id")
        #expect(invalidJobById == nil, "Should return nil for invalid ID")
    }
    
    @Test("JobViewModel auto-load integration")
    func jobViewModelAutoLoadIntegration() async throws {
        let viewModel = makeUnauthenticatedJobViewModel()
        
        // Test that loadMoreJobs requires authentication
        viewModel.loadMoreJobs()
        
        #expect(viewModel.jobs.isEmpty, "Should not load jobs without authentication")
        #expect(!viewModel.isLoading, "Should not be loading without authentication")
    }

    @Test("Favorites and undo do not hide jobs from the deck")
    func dataPersistenceDismissedJobState() {
        let dataPersistence = DataPersistence.shared
        dataPersistence.clearSwipeHistory()
        defer { dataPersistence.clearSwipeHistory() }

        dataPersistence.saveSwipe(
            jobId: "job-1",
            action: .favorite,
            jobTitle: "iOS Developer",
            jobCompany: "Acme"
        )
        #expect(!dataPersistence.hasDismissedJob("job-1"))

        dataPersistence.saveSwipe(
            jobId: "job-1",
            action: .like,
            jobTitle: "iOS Developer",
            jobCompany: "Acme"
        )
        #expect(dataPersistence.hasDismissedJob("job-1"))

        dataPersistence.saveSwipe(
            jobId: "job-1",
            action: .undo,
            jobTitle: "iOS Developer",
            jobCompany: "Acme"
        )
        #expect(!dataPersistence.hasDismissedJob("job-1"))
        #expect(!dataPersistence.isJobLiked("job-1"))

        dataPersistence.saveSwipe(
            jobId: "job-2",
            action: .dislike,
            jobTitle: "Designer",
            jobCompany: "Studio"
        )
        #expect(dataPersistence.getDismissedJobIds() == Set(["job-2"]))
    }

    @Test("Swipe deck can show viewed jobs again without clearing history")
    func swipeDeckCanShowViewedJobsAgain() {
        let dataPersistence = DataPersistence.shared
        dataPersistence.clearSwipeHistory()
        defer { dataPersistence.clearSwipeHistory() }

        let jobs = [
            makeJob(id: "job-1"),
            makeJob(id: "job-1"),
            makeJob(id: "job-2")
        ]

        dataPersistence.saveSwipe(
            jobId: "job-1",
            action: .like,
            jobTitle: "iOS Developer",
            jobCompany: "Acme"
        )
        dataPersistence.saveSwipe(
            jobId: "job-2",
            action: .dislike,
            jobTitle: "Designer",
            jobCompany: "Studio"
        )

        let viewModel = SwipeDeckViewModel()
        viewModel.setJobs(jobs)

        #expect(!viewModel.hasCurrentCard)
        #expect(viewModel.totalJobs == 0)

        viewModel.showViewedJobsAgain(jobs)

        #expect(viewModel.hasCurrentCard)
        #expect(viewModel.totalJobs == 2)
        #expect(viewModel.currentJob?.id == "job-1")
    }

    private func decode<T: Decodable>(_ type: T.Type, from json: String) throws -> T {
        let data = try #require(json.data(using: .utf8))
        return try JSONDecoder.superJob.decode(type, from: data)
    }

    private func makeJob(id: String) -> Job {
        Job(
            id: id,
            title: "iOS Developer",
            company: "Acme",
            location: "Москва",
            salary: "100 000 ₽",
            description: "Build apps",
            companyDescription: "Tech company",
            requirements: [],
            responsibilities: []
        )
    }

    private func makeUnauthenticatedJobViewModel() -> JobViewModel {
        OAuthService.shared.logout()
        OAuthService.shared.checkAuthenticationStatus()
        let viewModel = JobViewModel()
        viewModel.isAuthenticated = false
        return viewModel
    }

}
