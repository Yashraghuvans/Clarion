@IsTest
private class AICalloutPromptBridgeTest {
    private class PromptGenerationsMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;

        PromptGenerationsMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HttpResponse respond(HttpRequest req) {
            System.assert(req.getEndpoint().contains('/einstein/prompt-templates/'));
            System.assertEquals('POST', req.getMethod());
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    private static AICalloutService.BriefRequest sampleRequest() {
        AICalloutService.BriefRequest request = new AICalloutService.BriefRequest();
        request.assetId = UserInfo.getUserId();
        request.assetName = 'Test Pump A';
        request.primaryFailureCode = 'BEARING-021';
        request.assetFamily = 'Centrifugal Pump';
        request.failureHistory = new FailureHistoryTool.Output();
        request.similarFailures = new SimilarFailureTool.Output();
        request.approvedProcedure = new ApprovedProcedureTool.Output();
        return request;
    }

    private static String validBriefJson() {
        return '{\n' +
            '  "summary": "LLM summary for bearing pattern.",\n' +
            '  "rankedCauses": [\n' +
            '    {\n' +
            '      "causeLabel": "Bearing lubrication failure",\n' +
            '      "confidence": "High",\n' +
            '      "evidenceSummary": "Two repeat work orders on asset."\n' +
            '    }\n' +
            '  ],\n' +
            '  "missingInformation": ["Vibration baseline"],\n' +
            '  "recommendedChecks": ["SOP-M-014"]\n' +
            '}';
    }

    @IsTest
    static void parseModelJson_mapsBriefFields() {
        AICalloutPromptBridge.testResponseText = '```json\n' + validBriefJson() + '\n```';

        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutPromptBridge.invoke(
            AICalloutPromptBridge.DEFAULT_TEMPLATE_DEV_NAME,
            sampleRequest()
        );
        Test.stopTest();

        AICalloutPromptBridge.testResponseText = null;

        System.assertEquals('LLM summary for bearing pattern.', brief.summary);
        System.assertEquals(1, brief.rankedCauses.size());
        System.assertEquals('Suggested', brief.rankedCauses[0].verificationStatus);
        System.assertEquals('High', brief.rankedCauses[0].confidence);
        System.assertEquals(1, brief.missingInformation.size());
        System.assert(brief.invocationPath.startsWith('PromptBuilder:'));
    }

    @IsTest
    static void invoke_requiresDeveloperName() {
        Boolean threw = false;
        try {
            AICalloutPromptBridge.invoke('', sampleRequest());
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('developer name'));
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void invoke_requiresRequest() {
        Boolean threw = false;
        try {
            AICalloutPromptBridge.invoke(AICalloutPromptBridge.DEFAULT_TEMPLATE_DEV_NAME, null);
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('Brief request'));
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void invoke_notStubbedInTest_throws() {
        AICalloutPromptBridge.testResponseText = null;
        Boolean threw = false;
        try {
            AICalloutPromptBridge.invoke(AICalloutPromptBridge.DEFAULT_TEMPLATE_DEV_NAME, sampleRequest());
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('not stubbed'));
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void parseModelJson_invalidJson_throws() {
        Boolean threw = false;
        try {
            AICalloutPromptBridge.parseModelJson('not-json');
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('valid JSON'));
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void parseModelJson_missingSummary_throws() {
        Boolean threw = false;
        try {
            AICalloutPromptBridge.parseModelJson('{"rankedCauses":[{"causeLabel":"x"}]}');
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('summary or rankedCauses'));
        }
        System.assertEquals(true, threw);
    }

    @IsTest
    static void restCallout_success_parsesGeneration() {
        Map<String, Object> generation = new Map<String, Object>{ 'text' => validBriefJson() };
        String restBody = JSON.serialize(
            new Map<String, Object>{ 'generations' => new List<Object>{ generation } }
        );
        Test.setMock(
            HttpCalloutMock.class,
            new PromptGenerationsMock(200, restBody)
        );
        AICalloutPromptBridge.forceRestCallInTest = true;

        Test.startTest();
        AICalloutService.EvidenceBrief brief = AICalloutPromptBridge.invoke(
            'PIC_Investigation_Brief',
            sampleRequest()
        );
        Test.stopTest();

        AICalloutPromptBridge.forceRestCallInTest = false;

        System.assertEquals('LLM summary for bearing pattern.', brief.summary);
        System.assertEquals(1, brief.rankedCauses.size());
    }

    @IsTest
    static void restCallout_httpError_throws() {
        Test.setMock(
            HttpCalloutMock.class,
            new PromptGenerationsMock(500, '{"error":"fail"}')
        );
        AICalloutPromptBridge.forceRestCallInTest = true;

        Boolean threw = false;
        Test.startTest();
        try {
            AICalloutPromptBridge.invoke('PIC_Investigation_Brief', sampleRequest());
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('HTTP 500'));
        }
        Test.stopTest();

        AICalloutPromptBridge.forceRestCallInTest = false;
        System.assertEquals(true, threw);
    }

    @IsTest
    static void restCallout_emptyGenerations_throws() {
        Test.setMock(
            HttpCalloutMock.class,
            new PromptGenerationsMock(200, '{"generations":[]}')
        );
        AICalloutPromptBridge.forceRestCallInTest = true;

        Boolean threw = false;
        Test.startTest();
        try {
            AICalloutPromptBridge.invoke('PIC_Investigation_Brief', sampleRequest());
        } catch (AICalloutService.AICalloutException e) {
            threw = true;
            System.assert(e.getMessage().contains('no generations'));
        }
        Test.stopTest();

        AICalloutPromptBridge.forceRestCallInTest = false;
        System.assertEquals(true, threw);
    }
}
