/**
 * Prompt Builder via same-org REST (packaging-safe — no ConnectApi.EinsteinLLM compile dependency).
 * POST /services/data/v62.0/einstein/prompt-templates/{developerName}/generations
 */
public with sharing class AICalloutPromptBridge {
    public static final String DEFAULT_TEMPLATE_DEV_NAME = 'PIC_Investigation_Brief';
    public static final String INPUT_CONTEXT = 'Input:Context';
    private static final String API_VERSION = 'v62.0';

    @TestVisible
    private static String testResponseText;

    /** When true in tests, exercises REST callout (use with HttpCalloutMock). */
    @TestVisible
    private static Boolean forceRestCallInTest = false;

    public static AICalloutService.EvidenceBrief invoke(
        String developerName,
        AICalloutService.BriefRequest request
    ) {
        if (String.isBlank(developerName)) {
            throw new AICalloutService.AICalloutException('Prompt template developer name is required.');
        }
        if (request == null) {
            throw new AICalloutService.AICalloutException('Brief request is required.');
        }

        String responseText;
        if (Test.isRunningTest() && !forceRestCallInTest) {
            if (String.isBlank(testResponseText)) {
                throw new AICalloutService.AICalloutException(
                    'Prompt Builder bridge is not stubbed in this test.'
                );
            }
            responseText = testResponseText;
        } else {
            responseText = callPromptTemplateRest(developerName, buildContextJson(request));
        }

        AICalloutService.EvidenceBrief brief = parseModelJson(responseText);
        brief.invocationPath = 'PromptBuilder:' + developerName;
        return brief;
    }

    private static String buildContextJson(AICalloutService.BriefRequest request) {
        Map<String, Object> payload = new Map<String, Object>();
        payload.put('assetId', request.assetId);
        payload.put('assetName', request.assetName);
        payload.put('primaryFailureCode', request.primaryFailureCode);
        payload.put('assetFamily', request.assetFamily);
        payload.put('failureHistory', request.failureHistory);
        payload.put('similarFailures', request.similarFailures);
        payload.put('approvedProcedure', request.approvedProcedure);
        payload.put(
            'instructions',
            'Summarize evidence only. All causes must be Suggested, never Confirmed. Do not invent work orders.'
        );
        return JSON.serialize(payload);
    }

    private static String callPromptTemplateRest(String developerName, String contextJson) {
        String encodedName = EncodingUtil.urlEncode(developerName, 'UTF-8');
        String endpoint =
            URL.getOrgDomainUrl().toExternalForm() +
            '/services/data/' +
            API_VERSION +
            '/einstein/prompt-templates/' +
            encodedName +
            '/generations';

        Map<String, Object> contextValue = new Map<String, Object>{ 'value' => contextJson };
        Map<String, Object> valueMap = new Map<String, Object>{ INPUT_CONTEXT => contextValue };
        Map<String, Object> body = new Map<String, Object>();
        body.put('isPreview', false);
        body.put('inputParams', new Map<String, Object>{ 'valueMap' => valueMap });
        body.put(
            'additionalConfig',
            new Map<String, Object>{
                'numGenerations' => 1,
                'temperature' => 0,
                'applicationName' => 'PromptTemplateGenerationsInvocable'
            }
        );

        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setMethod('POST');
        req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(120000);

        HttpResponse res;
        try {
            res = new Http().send(req);
        } catch (Exception e) {
            throw new AICalloutService.AICalloutException(
                'Prompt Builder HTTP call failed: ' + e.getMessage()
            );
        }

        if (res.getStatusCode() < 200 || res.getStatusCode() >= 300) {
            throw new AICalloutService.AICalloutException(
                'Prompt Builder HTTP ' +
                    res.getStatusCode() +
                    ': ' +
                    res.getBody()
            );
        }
        return extractGenerationTextFromRestBody(res.getBody());
    }

    private static String extractGenerationTextFromRestBody(String responseBody) {
        if (String.isBlank(responseBody)) {
            throw new AICalloutService.AICalloutException('Prompt Builder returned an empty body.');
        }
        Object parsed = JSON.deserializeUntyped(responseBody);
        if (!(parsed instanceof Map<String, Object>)) {
            throw new AICalloutService.AICalloutException('Prompt Builder returned unexpected JSON.');
        }
        Map<String, Object> root = (Map<String, Object>) parsed;
        Object generationsRaw = root.get('generations');
        if (!(generationsRaw instanceof List<Object>)) {
            throw new AICalloutService.AICalloutException('Prompt Builder response missing generations.');
        }
        List<Object> generations = (List<Object>) generationsRaw;
        if (generations.isEmpty()) {
            throw new AICalloutService.AICalloutException('Prompt Builder returned no generations.');
        }
        Object first = generations[0];
        if (!(first instanceof Map<String, Object>)) {
            throw new AICalloutService.AICalloutException('Prompt Builder generation shape is invalid.');
        }
        String text = (String) ((Map<String, Object>) first).get('text');
        if (String.isBlank(text)) {
            throw new AICalloutService.AICalloutException('Prompt Builder returned empty generation text.');
        }
        return text;
    }

    @TestVisible
    private static AICalloutService.EvidenceBrief parseModelJson(String raw) {
        if (String.isBlank(raw)) {
            throw new AICalloutService.AICalloutException('Model returned empty text.');
        }
        String jsonBody = stripMarkdownFences(raw.trim());

        Map<String, Object> root;
        try {
            root = (Map<String, Object>) JSON.deserializeUntyped(jsonBody);
        } catch (Exception e) {
            throw new AICalloutService.AICalloutException(
                'Model response was not valid JSON: ' + e.getMessage()
            );
        }

        AICalloutService.EvidenceBrief brief = new AICalloutService.EvidenceBrief();
        brief.summary = stringValue(root.get('summary'));
        brief.rankedCauses = parseCauses(root.get('rankedCauses'));
        brief.missingInformation = parseStringList(root.get('missingInformation'));
        brief.recommendedChecks = parseStringList(root.get('recommendedChecks'));

        if (String.isBlank(brief.summary) || brief.rankedCauses.isEmpty()) {
            throw new AICalloutService.AICalloutException(
                'Model JSON missing summary or rankedCauses.'
            );
        }
        return brief;
    }

    private static String stripMarkdownFences(String text) {
        if (text.startsWith('```')) {
            Integer firstNewline = text.indexOf('\n');
            if (firstNewline > 0) {
                text = text.substring(firstNewline + 1);
            }
            if (text.endsWith('```')) {
                text = text.substring(0, text.length() - 3);
            }
            return text.trim();
        }
        return text;
    }

    private static List<AICalloutService.RankedCause> parseCauses(Object raw) {
        List<AICalloutService.RankedCause> causes = new List<AICalloutService.RankedCause>();
        if (!(raw instanceof List<Object>)) {
            return causes;
        }
        for (Object item : (List<Object>) raw) {
            if (!(item instanceof Map<String, Object>)) {
                continue;
            }
            Map<String, Object> row = (Map<String, Object>) item;
            AICalloutService.RankedCause cause = new AICalloutService.RankedCause();
            cause.verificationStatus = 'Suggested';
            cause.causeLabel = stringValue(row.get('causeLabel'));
            cause.confidence = stringValue(row.get('confidence'));
            cause.evidenceSummary = stringValue(row.get('evidenceSummary'));
            if (String.isNotBlank(cause.causeLabel)) {
                causes.add(cause);
            }
        }
        return causes;
    }

    private static List<String> parseStringList(Object raw) {
        List<String> values = new List<String>();
        if (!(raw instanceof List<Object>)) {
            return values;
        }
        for (Object item : (List<Object>) raw) {
            String s = stringValue(item);
            if (String.isNotBlank(s)) {
                values.add(s);
            }
        }
        return values;
    }

    private static String stringValue(Object raw) {
        return raw == null ? null : String.valueOf(raw);
    }
}
