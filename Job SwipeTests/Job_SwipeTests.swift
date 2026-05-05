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

    private func decode<T: Decodable>(_ type: T.Type, from json: String) throws -> T {
        let data = try #require(json.data(using: .utf8))
        return try JSONDecoder.superJob.decode(type, from: data)
    }

    private func makeUnauthenticatedJobViewModel() -> JobViewModel {
        OAuthService.shared.logout()
        OAuthService.shared.checkAuthenticationStatus()
        let viewModel = JobViewModel()
        viewModel.isAuthenticated = false
        return viewModel
    }

}
