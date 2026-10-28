@IsTest
private class AICalloutServiceTest {
    private static AICalloutService.BriefRequest buildRequest() {
        AICalloutService.BriefRequest request = new AICalloutService.BriefRequest();
        request.assetName = 'Test Pump A';
        request.primaryFailureCode = 'BEARING-021';
        request.assetFamily = 'Centrifugal Pump';

        request.failureHistory = new FailureHistoryTool.Output();
        request.failureHistory.dataQuality = AssetInvestigationService.DATA_QUALITY_SUFFICIENT;
        request.failureHistory.records = new List<FailureHistoryTool.HistoryRecord>();
        FailureHistoryTool.HistoryRecord r1 = new FailureHistoryTool.HistoryRecord();
        r1.failureCode = 'BEARING-021';
        request.failureHistory.records.add(r1);
        FailureHistoryTool.HistoryRecord r2 = new FailureHistoryTool.HistoryRecord();
        r2.failureCode = 'BEARING-021';
        request.failureHistory.records.add(r2);

        request.similarFailures = new SimilarFailureTool.Output();
        request.similarFailures.matchCount = 3;

        request.approvedProcedure = new ApprovedProcedureTool.Output();
        request.approvedProcedure.procedureFound = true;
        request.approvedProcedure.procedureReference = 'SOP-TEST';
        request.approvedProcedure.procedureSummary = 'Inspect bearing.';
        return request;
    }

    @IsTest
    static void generateBrief_ranksRepeatFailure() {
        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutService.generateBrief(buildRequest());
        Test.stopTest();

        System.assertNotEquals(null, brief.summary);
        System.assertEquals(1, brief.rankedCauses.size());
        System.assertEquals('Suggested', brief.rankedCauses[0].verificationStatus);
        System.assertEquals('High', brief.rankedCauses[0].confidence);
        System.assert(brief.recommendedChecks.size() > 0);
        System.assertEquals('GroundedComposer', brief.invocationPath);
    }

    @IsTest
    static void generateBrief_nullRequest_throws() {
        Boolean threw = false;
        try {
            AICalloutService.generateBrief(null);
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void generateBrief_usesPromptBridgeWhenConfigured() {
        PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new PIC_Copilot_Settings__c();
        }
        settings.Prompt_Template_Developer_Name__c = 'PIC_Investigation_Brief';
        upsert settings;

        AICalloutPromptBridge.testResponseText =
            '{"summary":"Bridge path","rankedCauses":[{"causeLabel":"Cause A","confidence":"Medium","evidenceSummary":"From prompt."}]}';

        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutService.generateBrief(buildRequest());
        Test.stopTest();

        AICalloutPromptBridge.testResponseText = null;
        settings.Prompt_Template_Developer_Name__c = null;
        upsert settings;

        System.assertEquals('Bridge path', brief.summary);
        System.assert(brief.invocationPath.startsWith('PromptBuilder:'));
    }

    @IsTest
    static void generateBrief_mediumConfidenceFromSimilarCount() {
        AICalloutService.BriefRequest request = buildRequest();
        request.failureHistory.records = new List<FailureHistoryTool.HistoryRecord>();
        FailureHistoryTool.HistoryRecord single = new FailureHistoryTool.HistoryRecord();
        single.failureCode = 'BEARING-021';
        request.failureHistory.records.add(single);
        request.similarFailures.matchCount = 4;

        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutService.generateBrief(request);
        Test.stopTest();

        System.assertEquals('Medium', brief.rankedCauses[0].confidence);
    }

    @IsTest
    static void generateBrief_sparseHistoryAddsMissingInfo() {
        AICalloutService.BriefRequest request = buildRequest();
        request.failureHistory.dataQuality = AssetInvestigationService.DATA_QUALITY_SPARSE;
        request.failureHistory.records = new List<FailureHistoryTool.HistoryRecord>();
        FailureHistoryTool.HistoryRecord single = new FailureHistoryTool.HistoryRecord();
        single.failureCode = 'BEARING-021';
        request.failureHistory.records.add(single);
        request.similarFailures.matchCount = 0;

        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutService.generateBrief(request);
        Test.stopTest();

        System.assertEquals('Low', brief.rankedCauses[0].confidence);
        System.assert(!brief.missingInformation.isEmpty());
    }

    @IsTest
    static void isBriefUsable_validatesShape() {
        System.assertEquals(false, AICalloutService.isBriefUsable(null));

        AICalloutService.EvidenceBrief empty = new AICalloutService.EvidenceBrief();
        System.assertEquals(false, AICalloutService.isBriefUsable(empty));

        AICalloutService.EvidenceBrief brief = new AICalloutService.EvidenceBrief();
        brief.summary = 'Ok';
        brief.rankedCauses = new List<AICalloutService.RankedCause>();
        System.assertEquals(false, AICalloutService.isBriefUsable(brief));

        AICalloutService.RankedCause cause = new AICalloutService.RankedCause();
        cause.causeLabel = 'Test';
        brief.rankedCauses.add(cause);
        System.assertEquals(true, AICalloutService.isBriefUsable(brief));
    }
}
