//
//  Job_SwipeTests.swift
//  Job SwipeTests
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Testing
@testable import Job_Swipe

struct Job_SwipeTests {

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
    }
    
    // MARK: - Job Loading Tests
    
    @Test("JobViewModel requires authentication")
    func jobViewModelRequiresAuthentication() async throws {
        let viewModel = JobViewModel()
        
        #expect(viewModel.jobs.isEmpty, "Jobs should be empty initially")
        #expect(!viewModel.isLoading, "Should not be loading initially")
        #expect(!viewModel.isAuthenticated, "Should not be authenticated initially")
        
        viewModel.loadJobs()
        
        // Wait a moment for sync operation
        try await Task.sleep(nanoseconds: 50_000_000) // 0.05 seconds
        
        #expect(viewModel.jobs.isEmpty, "Jobs should remain empty without authentication")
        #expect(viewModel.errorMessage != nil, "Should have error message about authentication")
        #expect(!viewModel.isLoading, "Should not be loading after completion")
    }
    
    @Test("JobViewModel handles initial state correctly")
    func jobViewModelInitialState() async throws {
        let viewModel = JobViewModel()
        
        #expect(viewModel.jobs.isEmpty, "Jobs should be empty initially")
        #expect(!viewModel.isLoading, "Should not be loading initially")
        #expect(!viewModel.hasJobs, "hasJobs should return false initially")
        #expect(viewModel.jobCount == 0, "Job count should be 0 initially")
        #expect(viewModel.currentPage == 0, "Current page should be 0 initially")
        #expect(viewModel.hasMoreJobs, "hasMoreJobs should be true initially")
    }
    
    @Test("JobViewModel utility methods handle empty state")
    func jobViewModelUtilityMethods() async throws {
        let viewModel = JobViewModel()
        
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
        let viewModel = JobViewModel()
        
        // Test that loadMoreJobs requires authentication
        viewModel.loadMoreJobs()
        
        #expect(viewModel.jobs.isEmpty, "Should not load jobs without authentication")
        #expect(!viewModel.isLoading, "Should not be loading without authentication")
    }

}
